import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from django.db import connection
tables = connection.introspection.table_names()
with open('db_status.txt', 'w') as f:
    f.write("Tables: " + str(tables) + "\n")
    if 'dashboard_promocode' in tables:
        f.write("SUCCESS: dashboard_promocode exists!\n")
    else:
        f.write("FAILED: table not found\n")
