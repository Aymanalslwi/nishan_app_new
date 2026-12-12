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
    if not (request.user.is_authenticated and request.user.is_superuser):
        return HttpResponse("Forbidden", status=403)
    try:
        call_command('migrate', interactive=False)
        return HttpResponse("Migrations applied successfully! You can now return to the dashboard.")
    except Exception as e:
        return HttpResponse(f"Error applying migrations: {str(e)}", status=500)

import os
from django.urls import re_path
from django.views.static import serve
from dashboard.views import (
    landing_page,
    about_page,
    privacy_page,
    terms_page,
    free_fire_check_view,
    free_fire_lookup_api,
    free_fire_compare_api,
    game_checker_hub_view,
    game_lookup_api,
)


def app_ads_txt(request):
    file_path = os.path.join(settings.BASE_DIR, 'app-ads.txt')
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            content = f.read()
    except Exception:
        content = "google.com, pub-3718776907196936, DIRECT, f08c47fec0942fa0\n"

    response = HttpResponse(content, content_type="text/plain; charset=utf-8")
    response["Access-Control-Allow-Origin"] = "*"
    return response


urlpatterns = [
    re_path(r'^app-ads\.txt/?$', app_ads_txt, name='app_ads_txt'),
    re_path(r'^ads\.txt/?$', app_ads_txt, name='ads_txt'),
    path('', landing_page, name='landing'),
    path('about/', about_page, name='about_page'),
    path('about', about_page),
    path('check/', game_checker_hub_view, name='check_hub'),
    path('check', game_checker_hub_view),
    path('game-check/', game_checker_hub_view, name='game_checker_hub'),
    path('game-check', game_checker_hub_view),
    path('api/game-lookup/', game_lookup_api, name='game_lookup_api'),
    path('free-fire-check/', free_fire_check_view, name='free_fire_check'),
    path('free-fire-check', free_fire_check_view),
    path('ff-check/', free_fire_check_view, name='ff_check'),
    path('ff-check', free_fire_check_view),
    path('api/free-fire-lookup/', free_fire_lookup_api, name='free_fire_lookup_api'),
    path('api/free-fire-compare/', free_fire_compare_api, name='free_fire_compare_api'),
    path('privacy-policy/', privacy_page, name='privacy_policy'),
    path('privacy-policy', privacy_page),
    path('privacy/', privacy_page, name='privacy_alias'),
    path('privacy', privacy_page),
    path('privacy.html', privacy_page, name='privacy_html'),
    path('delete-account/', privacy_page, name='delete_account_policy'),
    path('terms/', terms_page, name='terms_page'),
    path('terms', terms_page),
    path('terms-of-service/', terms_page, name='terms_of_service'),
    path('zr74-vbnx-39qp0/', admin.site.urls),
    path('api/', include('api.urls')),
    path('xkq92-mntp-8812z/', include('dashboard.urls')),
    path('migrate_db/', run_migrations),
]

urlpatterns += [
    re_path(r'^media/(?P<path>.*)$', serve, {'document_root': settings.MEDIA_ROOT}),
    re_path(r'^static/(?P<path>.*)$', serve, {'document_root': settings.STATIC_ROOT}),
]

# Trigger reload
