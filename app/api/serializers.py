from rest_framework import serializers
from .models import DeploymentRecord, UploadedArtifact


class DeploymentRecordSerializer(serializers.ModelSerializer):
    class Meta:
        model = DeploymentRecord
        fields = [
            "id",
            "service_name",
            "version",
            "environment",
            "status",
            "commit_sha",
            "notes",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]


class UploadedArtifactSerializer(serializers.ModelSerializer):
    class Meta:
        model = UploadedArtifact
        fields = [
            "id",
            "filename",
            "s3_bucket",
            "s3_key",
            "size_bytes",
            "content_type",
            "uploaded_at",
        ]
        read_only_fields = fields


class ArtifactUploadInputSerializer(serializers.Serializer):
    file = serializers.FileField()
