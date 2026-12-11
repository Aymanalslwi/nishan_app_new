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

def privacy_policy(request):
    html_content = """
    <!DOCTYPE html>
    <html lang="ar" dir="rtl">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>سياسة الخصوصية - تطبيق نيشان (Nishan)</title>
        <style>
            body {
                font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                background-color: #0d1117;
                color: #c9d1d9;
                line-height: 1.6;
                padding: 20px;
                max-width: 800px;
                margin: 0 auto;
            }
            h1, h2 {
                color: #58a6ff;
            }
            .container {
                background: #161b22;
                padding: 30px;
                border-radius: 8px;
                border: 1px solid #30363d;
            }
            hr {
                border: 0;
                border-top: 1px solid #30363d;
                margin: 20px 0;
            }
            .en {
                direction: ltr;
                text-align: left;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>سياسة الخصوصية لتطبيق نيشان (Nishan)</h1>
            <p>آخر تحديث: 8 يوليو 2026</p>
            <p>نحن في تطبيق <strong>نيشان (Nishan)</strong> نلتزم بحماية خصوصيتك وأمان بياناتك. توضح هذه السياسة البيانات التي نجمعها وكيفية استخدامها وحمايتها.</p>
            
            <h2>1. البيانات التي نجمعها</h2>
            <ul>
                <li><strong>بيانات الحساب:</strong> البريد الإلكتروني، اسم المستخدم، لتسجيل الدخول وإدارة الرصيد.</li>
                <li><strong>بيانات الجهاز:</strong> رمز الإشعارات (FCM Token) لإرسال التحديثات والتنبيهات الهامة.</li>
                <li><strong>معلومات الدفع:</strong> يتم الدفع بشكل آمن ومشفر بالكامل عبر نظام الفوترة الرسمي لجوجل بلاي (Google Play Billing)، ولا نقوم بحفظ أو معالجة أي بيانات بطاقات ائتمانية على خوادمنا.</li>
            </ul>
            
            <h2>2. حماية البيانات</h2>
            <p>يتم نقل جميع البيانات بشكل مشفر وآمن عبر بروتوكولات HTTPS المشفرة، ويتم حمايتها بأعلى معايير الأمان المتبعة.</p>
            
            <h2>3. التواصل معنا</h2>
            <p>إذا كان لديك أي استفسار حول سياسة الخصوصية، يمكنك التواصل معنا عبر البريد الإلكتروني.</p>
            
            <hr>
            
            <div class="en">
                <h1>Privacy Policy for Nishan App</h1>
                <p>Last updated: July 8, 2026</p>
                <p>We at <strong>Nishan App</strong> are committed to protecting your privacy and data security. This policy describes what data we collect and how we use and protect it.</p>
                
                <h2>1. Data We Collect</h2>
                <ul>
                    <li><strong>Account Data:</strong> Email, username, used for login and user balance management.</li>
                    <li><strong>Device Data:</strong> Notification tokens (FCM Token) used to send alerts and updates.</li>
                    <li><strong>Payment Information:</strong> Payments are processed securely and fully encrypted through the official Google Play Billing system. We do not store or process credit card information on our servers.</li>
                </ul>
                
                <h2>2. Data Protection</h2>
                <p>All data is transmitted securely and encrypted via HTTPS protocols and protected in accordance with standard safety practices.</p>
                
                <h2>3. Contact Us</h2>
                <p>If you have any questions about this privacy policy, please contact us via email.</p>
            </div>
        </div>
    </body>
    </html>
    """
    return HttpResponse(html_content)

import os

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

from dashboard.views import landing_page, free_fire_check_view, free_fire_lookup_api, free_fire_compare_api, game_checker_hub_view, game_lookup_api
from django.urls import re_path

urlpatterns = [
    re_path(r'^app-ads\.txt/?$', app_ads_txt, name='app_ads_txt'),
    re_path(r'^ads\.txt/?$', app_ads_txt, name='ads_txt'),
    path('', landing_page, name='landing'),
    path('game-check/', game_checker_hub_view, name='game_checker_hub'),
    path('game-check', game_checker_hub_view),
    path('check/', game_checker_hub_view, name='check_hub_alias'),
    path('api/game-lookup/', game_lookup_api, name='game_lookup_api'),
    path('free-fire-check/', free_fire_check_view, name='free_fire_check'),
    path('free-fire-check', free_fire_check_view),
    path('ff-check/', free_fire_check_view, name='ff_check'),
    path('ff-check', free_fire_check_view),
    path('api/free-fire-lookup/', free_fire_lookup_api, name='free_fire_lookup_api'),
    path('api/free-fire-compare/', free_fire_compare_api, name='free_fire_compare_api'),
    path('zr74-vbnx-39qp0/', admin.site.urls),
    path('api/', include('api.urls')),
    path('xkq92-mntp-8812z/', include('dashboard.urls')),
    path('migrate_db/', run_migrations),
    path('privacy-policy/', privacy_policy, name='privacy_policy'),
    path('privacy-policy', privacy_policy),
    path('privacy/', privacy_policy, name='privacy_alias'),
    path('privacy', privacy_policy),
    path('privacy.html', privacy_policy, name='privacy_html'),
]

from django.urls import re_path
from django.views.static import serve

urlpatterns += [
    re_path(r'^media/(?P<path>.*)$', serve, {'document_root': settings.MEDIA_ROOT}),
    re_path(r'^static/(?P<path>.*)$', serve, {'document_root': settings.STATIC_ROOT}),
]

# Trigger reload
