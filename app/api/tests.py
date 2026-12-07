from io import BytesIO
from unittest.mock import MagicMock, patch

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from rest_framework import status
from rest_framework.test import APITestCase

from .models import DeploymentRecord


class CloudDeployAPITests(APITestCase):
    def test_root_overview(self):
        response = self.client.get("/")
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["platform"], "CloudDeploy")
        self.assertIn("health", response.data["endpoints"])

    def test_health_endpoint_healthy_db(self):
        response = self.client.get("/api/health/")
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["status"], "healthy")
        self.assertEqual(response.data["checks"]["database"]["status"], "healthy")

    def test_deployment_crud(self):
        payload = {
            "service_name": "billing-api",
            "version": "1.2.0",
            "environment": "staging",
            "status": "succeeded",
            "commit_sha": "abc1234",
            "notes": "Initial automated deploy",
        }
        create_resp = self.client.post("/api/deployments/", payload, format="json")
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        record_id = create_resp.data["id"]

        list_resp = self.client.get("/api/deployments/")
        self.assertEqual(list_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(list_resp.data), 1)

        detail_resp = self.client.get(f"/api/deployments/{record_id}/")
        self.assertEqual(detail_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(detail_resp.data["service_name"], "billing-api")

        patch_resp = self.client.patch(
            f"/api/deployments/{record_id}/", {"version": "1.2.1"}, format="json"
        )
        self.assertEqual(patch_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(patch_resp.data["version"], "1.2.1")

        delete_resp = self.client.delete(f"/api/deployments/{record_id}/")
        self.assertEqual(delete_resp.status_code, status.HTTP_204_NO_CONTENT)
        self.assertEqual(DeploymentRecord.objects.count(), 0)

    @override_settings(AWS_S3_BUCKET_NAME="clouddeploy-test-bucket")
    @patch("api.services.boto3.client")
    def test_s3_health_check_uses_iam_chain(self, mock_boto_client):
        mock_s3 = MagicMock()
        mock_boto_client.return_value = mock_s3

        response = self.client.get("/api/health/")
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["checks"]["s3"]["status"], "healthy")
        mock_s3.head_bucket.assert_called_once_with(Bucket="clouddeploy-test-bucket")

    @override_settings(AWS_S3_BUCKET_NAME="clouddeploy-test-bucket")
    @patch("api.services.boto3.client")
    def test_artifact_upload_to_s3(self, mock_boto_client):
        mock_s3 = MagicMock()
        mock_boto_client.return_value = mock_s3

        sample_file = SimpleUploadedFile(
            "release.txt", b"clouddeploy-artifact-body", content_type="text/plain"
        )
        response = self.client.post("/api/uploads/", {"file": sample_file}, format="multipart")
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data["filename"], "release.txt")
        self.assertEqual(response.data["s3_bucket"], "clouddeploy-test-bucket")
        mock_s3.upload_fileobj.assert_called_once()
