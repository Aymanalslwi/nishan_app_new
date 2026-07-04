import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import User
from django.db.models import Count

# Clear FCM tokens that are duplicated
duplicates = User.objects.values('fcm_token').annotate(count=Count('id')).filter(count__gt=1)

for dup in duplicates:
    token = dup['fcm_token']
    if token:
        # Keep the one that was most recently updated
        users = User.objects.filter(fcm_token=token).order_by('-last_login')
        for u in users[1:]:
            print(f"Clearing duplicate FCM token for user: {u.username}")
            u.fcm_token = None
            u.save()

print("FCM tokens cleaned up!")
