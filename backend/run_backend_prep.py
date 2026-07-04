import os
import django
from django.core.management import call_command

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

try:
    print("1. Running database migrations...")
    call_command('makemigrations', 'api')
    call_command('migrate')
    print("✅ Database migrations applied successfully!")
    
    print("\n2. Synchronizing services from Mega Center...")
    call_command('import_mega_services')
    print("✅ Services synchronized successfully!")
    
except Exception as e:
    print(f"\n❌ Error occurred: {e}")
