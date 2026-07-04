import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.apps import apps
dashboard_app = apps.get_app_config('dashboard')
print("Dashboard models:", dashboard_app.get_models())
for model in dashboard_app.get_models():
    print(model.__name__)
