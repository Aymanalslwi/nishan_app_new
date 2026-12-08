import os
import django
import requests
import base64
import json

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Transaction
from api.services.mega_center_service import MegaCenterService

tx = Transaction.objects.filter(status='Pending').exclude(provider_response__in=['', 'إرسال الطلب للمزود...', 'معالجة يدوية (لا توجد باقة محددة)']).first()
if tx:
    print(f'Found Transaction: {tx.id}, Provider Order ID: {tx.provider_response}')
    
    # Do raw request to see real json
    username, api_key, _ = MegaCenterService._get_credentials()
    auth_str = f"{username}:{api_key}"
    auth_bytes = auth_str.encode('utf-8')
    auth_b64 = base64.b64encode(auth_bytes).decode('utf-8')
    headers = {
        'Authorization': f'Basic {auth_b64}',
        'User-Agent': 'Test'
    }
    payload = {
        'request': 'orderstatus',
        'id': tx.provider_response
    }
    r = requests.post('https://megatec-center.com/api/rest.php', data=payload, headers=headers)
    print("RAW JSON:", r.text)
else:
    print("No pending transactions found with a valid provider order ID.")
