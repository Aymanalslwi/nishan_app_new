import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.services.email_service import EmailService
try:
    print(EmailService.send_otp('test@test.com'))
except Exception as e:
    import traceback
    traceback.print_exc()
