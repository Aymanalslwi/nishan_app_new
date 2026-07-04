import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import User
from django.db.models import Count

# البحث عن الإيميلات المكررة
duplicates = User.objects.values('email').annotate(count=Count('id')).filter(count__gt=1)

for dup in duplicates:
    email = dup['email']
    if email:
        users = User.objects.filter(email=email).order_by('id')
        # نحتفظ بأول حساب فقط ونحذف البقية المكررة
        for u in users[1:]:
            print(f"Deleting duplicate user: {u.username} with email {email}")
            u.delete()

# التأكد من أن الإيميلات الفارغة قيمتها None لتجنب مشكلة Unique Constraint
empty_users = User.objects.filter(email='')
for u in empty_users:
    u.email = None
    u.save()

print("تم تنظيف الحسابات المكررة بنجاح!")
