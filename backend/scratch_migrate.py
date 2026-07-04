import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.db import connection

queries = [
    "ALTER TABLE api_user ADD COLUMN IF NOT EXISTS last_active timestamp with time zone NULL;",
    "ALTER TABLE api_user ADD COLUMN IF NOT EXISTS registration_source varchar(20) DEFAULT 'Email' NOT NULL;",
    "ALTER TABLE api_adview ADD COLUMN IF NOT EXISTS ad_type varchar(20) DEFAULT 'Rewarded' NOT NULL;",
    "ALTER TABLE api_transaction ADD COLUMN IF NOT EXISTS package_name varchar(200) NULL;"
]

with connection.cursor() as cursor:
    for query in queries:
        try:
            cursor.execute(query)
            print(f"Success: {query}")
        except Exception as e:
            print(f"Error: {e}")
