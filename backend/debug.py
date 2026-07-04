import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

import traceback
from api.services.email_service import EmailService

try:
    res = EmailService.send_otp('aymanalslwi90@gmail.com')
    with open('debug.txt', 'w', encoding='utf-8') as f:
        f.write(str(res))
except Exception as e:
    with open('debug.txt', 'w', encoding='utf-8') as f:
        f.write(traceback.format_exc())
