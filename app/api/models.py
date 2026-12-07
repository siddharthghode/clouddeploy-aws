from django.db import models


class DeploymentRecord(models.Model):
    """Tracks application deployments managed by CloudDeploy."""

    class Status(models.TextChoices):
        PENDING = "pending", "Pending"
        DEPLOYING = "deploying", "Deploying"
        SUCCEEDED = "succeeded", "Succeeded"
        FAILED = "failed", "Failed"

    service_name = models.CharField(max_length=120)
    version = models.CharField(max_length=64)
    environment = models.CharField(max_length=32, default="dev")
    status = models.CharField(
        max_length=20,
        choices=Status.choices,
        default=Status.SUCCEEDED,
    )
    commit_sha = models.CharField(max_length=40, blank=True, default="")
    notes = models.TextField(blank=True, default="")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.service_name}@{self.version} ({self.environment})"


class UploadedArtifact(models.Model):
    """Metadata for artifacts uploaded to AWS S3 using EC2 IAM credentials."""

    filename = models.CharField(max_length=255)
    s3_bucket = models.CharField(max_length=255)
    s3_key = models.CharField(max_length=512, unique=True)
    size_bytes = models.PositiveBigIntegerField(default=0)
    content_type = models.CharField(max_length=128, default="application/octet-stream")
    uploaded_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-uploaded_at"]

    def __str__(self) -> str:
        return f"s3://{self.s3_bucket}/{self.s3_key}"
