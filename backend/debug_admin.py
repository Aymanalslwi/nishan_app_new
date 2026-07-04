import os
import sys
import django
import traceback

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_backend.settings')
django.setup()

from api.admin_views import admin_stats
from django.test import RequestFactory
from api.models import User

with open("debug_output.txt", "w", encoding="utf-8") as f:
    try:
        user = User.objects.filter(is_admin=True).first()
        if user:
            factory = RequestFactory()
            request = factory.get('/api/admin/stats/?timeframe=today')
            request.user = user
            response = admin_stats(request)
            f.write(f"STATUS CODE: {response.status_code}\n")
            f.write(f"DATA: {response.data}\n")
        else:
            f.write("No admin user found\n")
    except Exception as e:
        f.write("EXCEPTION CAUGHT:\n")
        f.write(traceback.format_exc())
