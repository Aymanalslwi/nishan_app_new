import os
import django
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.test import Client
c = Client()
response = c.post('/api/auth/send-otp', {'email': 'test@test.com'}, content_type='application/json')
print("STATUS:", response.status_code)
print("CONTENT:", response.content.decode('utf-8'))
