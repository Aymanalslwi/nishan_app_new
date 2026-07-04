import os
import django
from django.core.management import call_command

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

try:
    print("Making migrations...")
    call_command('makemigrations', 'api')
    print("Migrating...")
    call_command('migrate')
    print("Done!")
except Exception as e:
    print(f"Error: {e}")
