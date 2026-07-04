import os
import sys
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

import traceback
try:
    from api.services.email_service import EmailService
    res = EmailService.send_otp('test@test.com')
    with open(r'c:\Users\user\Desktop\aps\nishan_app_new\backend\debug_out.txt', 'w', encoding='utf-8') as f:
        f.write("SUCCESS:\n" + str(res))
except Exception as e:
    with open(r'c:\Users\user\Desktop\aps\nishan_app_new\backend\debug_out.txt', 'w', encoding='utf-8') as f:
        f.write("ERROR:\n" + traceback.format_exc())
