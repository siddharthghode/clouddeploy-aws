from django.contrib import admin
from .models import DeploymentRecord, UploadedArtifact


@admin.register(DeploymentRecord)
class DeploymentRecordAdmin(admin.ModelAdmin):
    list_display = ("service_name", "version", "environment", "status", "created_at")
    list_filter = ("environment", "status")
    search_fields = ("service_name", "version", "commit_sha")


@admin.register(UploadedArtifact)
class UploadedArtifactAdmin(admin.ModelAdmin):
    list_display = ("filename", "s3_bucket", "s3_key", "size_bytes", "uploaded_at")
    search_fields = ("filename", "s3_key")
