import os
import django
import nishan_project.settings

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')

# Manually override DATABASES to avoid any URL parsing issues with special characters locally
nishan_project.settings.DATABASES['default'] = {
    'ENGINE': 'django.db.backends.postgresql',
    'NAME': 'postgres',
    'USER': 'postgres.sclycdsjzzkysvdyeudd',
    'PASSWORD': 'Ayman770622872#',
    'HOST': 'aws-0-us-east-1.pooler.supabase.com',
    'PORT': '5432',
}

django.setup()

from api.models import User

try:
    print("Creating admin user in api.User...")
    user = User.objects.filter(username='admin').first()
    if not user:
        user = User(username='admin', email='aymanalslwi90@gmail.com')
    
    user.set_password('Ayman770622872#')
    user.is_admin = True
    user.save()
    print("Admin user created successfully! Username: admin, Password: Ayman770622872#")
except Exception as e:
    print(f"Error: {e}")
