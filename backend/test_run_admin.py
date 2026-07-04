import os
import sys
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_backend.settings')
django.setup()

from api.admin_views import *
from django.test import RequestFactory
from api.models import User

user = User.objects.filter(is_admin=True).first()
if user:
    factory = RequestFactory()
    request = factory.get('/api/admin/stats/?timeframe=today')
    request.user = user
    try:
        response = admin_stats(request)
        print("STATUS CODE:", response.status_code)
        print("DATA:", response.data)
    except Exception as e:
        import traceback
        traceback.print_exc()
else:
    print("No admin user found")
