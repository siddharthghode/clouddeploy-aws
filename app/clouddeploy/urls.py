"""Root URL configuration for CloudDeploy API."""

from django.contrib import admin
from django.urls import include, path
from api.views import RootOverviewView

urlpatterns = [
    path("", RootOverviewView.as_view(), name="root-overview"),
    path("admin/", admin.site.urls),
    path("api/", include("api.urls")),
]
