from datetime import datetime, timezone

from botocore.exceptions import BotoCoreError, ClientError, NoCredentialsError
from django.conf import settings
from rest_framework import generics, status
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import DeploymentRecord, UploadedArtifact
from .serializers import (
    ArtifactUploadInputSerializer,
    DeploymentRecordSerializer,
    UploadedArtifactSerializer,
)
from .services import check_database_health, check_s3_health, upload_file_to_s3


class RootOverviewView(APIView):
    """Lightweight API discovery endpoint at /."""

    def get(self, request):
        return Response(
            {
                "platform": "CloudDeploy",
                "version": settings.APP_VERSION,
                "environment": settings.APP_ENV,
                "endpoints": {
                    "health": "/api/health/",
                    "deployments": "/api/deployments/",
                    "uploads": "/api/uploads/",
                },
            }
        )


class HealthCheckView(APIView):
    """
    Health-check endpoint for load balancers, Docker healthchecks, and monitoring.
    Returns HTTP 200 when database is reachable, HTTP 503 otherwise.
    """

    def get(self, request):
        db_health = check_database_health()
        s3_health = check_s3_health()

        overall_healthy = db_health["status"] == "healthy"
        http_status = (
            status.HTTP_200_OK if overall_healthy else status.HTTP_503_SERVICE_UNAVAILABLE
        )

        return Response(
            {
                "status": "healthy" if overall_healthy else "degraded",
                "service": "clouddeploy-api",
                "version": settings.APP_VERSION,
                "environment": settings.APP_ENV,
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "checks": {
                    "database": db_health,
                    "s3": s3_health,
                },
            },
            status=http_status,
        )


class DeploymentListCreateView(generics.ListCreateAPIView):
    """List deployment records or create a new deployment entry in PostgreSQL."""

    queryset = DeploymentRecord.objects.all()
    serializer_class = DeploymentRecordSerializer


class DeploymentDetailView(generics.RetrieveUpdateDestroyAPIView):
    """Retrieve, update, or delete a specific deployment record."""

    queryset = DeploymentRecord.objects.all()
    serializer_class = DeploymentRecordSerializer


class ArtifactUploadView(APIView):
    """List uploaded S3 artifact metadata or upload a file to AWS S3 via EC2 IAM Role."""

    def get(self, request):
        artifacts = UploadedArtifact.objects.all()[:50]
        serializer = UploadedArtifactSerializer(artifacts, many=True)
        return Response(serializer.data)

    def post(self, request):
        input_serializer = ArtifactUploadInputSerializer(data=request.data)
        input_serializer.is_valid(raise_exception=True)
        uploaded_file = input_serializer.validated_data["file"]

        try:
            bucket, s3_key = upload_file_to_s3(uploaded_file)
        except ValueError as exc:
            return Response({"detail": str(exc)}, status=status.HTTP_400_BAD_REQUEST)
        except (NoCredentialsError, ClientError, BotoCoreError) as exc:
            return Response(
                {"detail": f"S3 upload failed: {exc}"},
                status=status.HTTP_502_BAD_GATEWAY,
            )

        artifact = UploadedArtifact.objects.create(
            filename=uploaded_file.name,
            s3_bucket=bucket,
            s3_key=s3_key,
            size_bytes=uploaded_file.size or 0,
            content_type=getattr(uploaded_file, "content_type", "") or "application/octet-stream",
        )
        return Response(
            UploadedArtifactSerializer(artifact).data,
            status=status.HTTP_201_CREATED,
        )
