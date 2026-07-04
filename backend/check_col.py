import os
import django
import sys

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.db import connection

try:
    with connection.cursor() as cursor:
        cursor.execute("SELECT column_name FROM information_schema.columns WHERE table_name='dashboard_notification' AND column_name='image';")
        row = cursor.fetchone()
        if row:
            print("YES_EXISTS")
        else:
            print("NO_DOES_NOT_EXIST")
            cursor.execute("ALTER TABLE dashboard_notification ADD COLUMN image varchar(100);")
            print("ADDED_NOW")
except Exception as e:
    print("ERROR:", e)
