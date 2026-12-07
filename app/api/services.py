"""
Infrastructure service checks and AWS S3 integration helpers.

AWS authentication relies exclusively on boto3's default credential chain
(EC2 IMDSv2 IAM instance profile on AWS). Static access keys are never used.
"""

from __future__ import annotations

import logging
import uuid
from pathlib import Path
from typing import Any

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError, NoCredentialsError
from django.conf import settings
from django.db import connections
from django.db.utils import OperationalError

logger = logging.getLogger(__name__)

_BOTO_CONFIG = Config(connect_timeout=2, read_timeout=5, retries={"max_attempts": 1})


def check_database_health() -> dict[str, Any]:
    """Verify PostgreSQL/DB connectivity by executing a lightweight SELECT 1."""
    try:
        conn = connections["default"]
        with conn.cursor() as cursor:
            cursor.execute("SELECT 1;")
            cursor.fetchone()
        return {"status": "healthy", "engine": conn.vendor}
    except OperationalError as exc:
        logger.error("Database health check failed: %s", exc)
        return {"status": "unhealthy", "error": "database connection failed"}


def check_s3_health() -> dict[str, Any]:
    """
    Verify S3 bucket reachability using EC2 IAM Role credentials if configured.
    Returns 'not_configured' locally when AWS_S3_BUCKET_NAME is empty.
    """
    bucket = settings.AWS_S3_BUCKET_NAME
    if not bucket:
        return {"status": "not_configured", "bucket": None}

    try:
        client = boto3.client("s3", region_name=settings.AWS_REGION, config=_BOTO_CONFIG)
        client.head_bucket(Bucket=bucket)
        return {"status": "healthy", "bucket": bucket}
    except NoCredentialsError:
        return {
            "status": "unavailable",
            "bucket": bucket,
            "detail": "No AWS IAM role or credentials found in environment",
        }
    except (ClientError, BotoCoreError) as exc:
        logger.warning("S3 health check failed for bucket %s: %s", bucket, exc)
        return {
            "status": "unhealthy",
            "bucket": bucket,
            "detail": str(exc),
        }


def upload_file_to_s3(file_obj: Any) -> tuple[str, str]:
    """Upload a Django UploadedFile to the configured S3 bucket under uploads/."""
    bucket = settings.AWS_S3_BUCKET_NAME
    if not bucket:
        raise ValueError("AWS_S3_BUCKET_NAME is not configured.")

    safe_name = Path(file_obj.name).name
    prefix = settings.AWS_S3_UPLOAD_PREFIX.rstrip("/")
    s3_key = f"{prefix}/{uuid.uuid4().hex}-{safe_name}"

    client = boto3.client("s3", region_name=settings.AWS_REGION, config=_BOTO_CONFIG)
    client.upload_fileobj(
        Fileobj=file_obj,
        Bucket=bucket,
        Key=s3_key,
        ExtraArgs={
            "ContentType": getattr(file_obj, "content_type", None) or "application/octet-stream",
            "ServerSideEncryption": "AES256",
        },
    )
    return bucket, s3_key
