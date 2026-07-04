import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.db import connection

try:
    with connection.cursor() as cursor:
        cursor.execute("ALTER TABLE dashboard_notification ADD COLUMN image varchar(100);")
    print("Column added successfully.")
except Exception as e:
    print("Error:", e)
