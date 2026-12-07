from django.urls import path
from .views import (
    ArtifactUploadView,
    DeploymentDetailView,
    DeploymentListCreateView,
    HealthCheckView,
)

urlpatterns = [
    path("health/", HealthCheckView.as_view(), name="api-health"),
    path("deployments/", DeploymentListCreateView.as_view(), name="deployment-list-create"),
    path("deployments/<int:pk>/", DeploymentDetailView.as_view(), name="deployment-detail"),
    path("uploads/", ArtifactUploadView.as_view(), name="artifact-upload"),
]
