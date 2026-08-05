import os
import django
import nishan_project.settings

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')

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

try:
    print("Ensuring database tables exist...")
    call_command('migrate', interactive=False)
    
    print("Loading original complete data (with all games, packages, prices, and images)...")
    fixture_path = os.path.join(os.path.dirname(__file__), 'api_seed.json')
    call_command('loaddata', fixture_path)
    print("Everything is back perfectly!")
except Exception as e:
    print(f"Error: {e}")
