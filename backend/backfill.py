import os
import django
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "core.settings")
django.setup()

from api.models import User
import random
from datetime import datetime

users = User.objects.filter(account_id__isnull=True)
count = 0
for u in users:
    now = datetime.now()
    prefix = now.strftime("%y%m")
    while True:
        random_part = f"{random.randint(10000, 99999)}"
        candidate = f"{prefix}{random_part}"
        if not User.objects.filter(account_id=candidate).exists():
            u.account_id = candidate
            break
    u.save(update_fields=['account_id'])
    count += 1
print(f"Backfilled {count} users.")
