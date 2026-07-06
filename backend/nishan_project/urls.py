"""
URL configuration for nishan_project project.

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/5.2/topics/http/urls/
Examples:
Function views
    1. Add an import:  from my_app import views
    2. Add a URL to urlpatterns:  path('', views.home, name='home')
Class-based views
    1. Add an import:  from other_app.views import Home
    2. Add a URL to urlpatterns:  path('', Home.as_view(), name='home')
Including another URLconf
    1. Import the include() function: from django.urls import include, path
    2. Add a URL to urlpatterns:  path('blog/', include('blog.urls'))
"""
from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static
from django.http import HttpResponse
from django.core.management import call_command

def run_migrations(request):
    try:
        call_command('makemigrations', 'api')
        call_command('makemigrations', 'dashboard')
        call_command('migrate')
        return HttpResponse("Migrations applied successfully! You can now return to the dashboard.")
    except Exception as e:
        return HttpResponse(f"Error applying migrations: {str(e)}")

from dashboard.views import landing_page

urlpatterns = [
    path('', landing_page, name='landing'),
    path('nishan-secure-admin/', admin.site.urls),
    path('api/', include('api.urls')),
    path('nishan-owner-panel/', include('dashboard.urls')),
    path('migrate_db/', run_migrations),
]

from django.urls import re_path
from django.views.static import serve

urlpatterns += [
    re_path(r'^media/(?P<path>.*)$', serve, {'document_root': settings.MEDIA_ROOT}),
    re_path(r'^static/(?P<path>.*)$', serve, {'document_root': settings.STATIC_ROOT}),
]

# Trigger reload
