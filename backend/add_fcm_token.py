import os
import django
import sys

# setup django
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.db import connection

with connection.cursor() as cursor:
    try:
        cursor.execute("ALTER TABLE api_user ADD COLUMN fcm_token VARCHAR(255) NULL;")
        print("Column fcm_token added successfully.")
    except Exception as e:
        print("Error adding column:", e)
