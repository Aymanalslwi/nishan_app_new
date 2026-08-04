import os
import django
import nishan_project.settings

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')

# Manually override DATABASES to avoid any URL parsing issues with special characters
nishan_project.settings.DATABASES['default'] = {
    'ENGINE': 'django.db.backends.postgresql',
    'NAME': 'postgres',
    'USER': 'postgres.sclycdsjzzkysvdyeudd',
    'PASSWORD': 'Ayman770622872#',
    'HOST': 'aws-0-us-east-1.pooler.supabase.com',
    'PORT': '5432',
}

django.setup()

from django.core.management import call_command
from django.db import connection

try:
    print("Filtering backup file to only include Games and Packages...")
    # Run the filter script
    filter_script = os.path.join(os.path.dirname(__file__), 'filter_dump.py')
    with open(filter_script, 'r', encoding='utf-8') as f:
        exec(f.read())
        
    print("Seeding database with clean data...")
    # Use absolute path to the clean fixture
    fixture_path = os.path.join(os.path.dirname(__file__), 'clean_dump.json')
    call_command('loaddata', fixture_path)
    print("Seeding complete! Everything is 100% ready.")
except Exception as e:
    print(f"Error: {e}")
