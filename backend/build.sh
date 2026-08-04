#!/usr/bin/env bash
# exit on error
set -o errexit

pip install -r requirements.txt

# Run migrations to ensure database schema is up-to-date
python manage.py migrate

# Create the admin user safely if it doesn't exist
python manage.py shell -c "
from django.contrib.auth import get_user_model
User = get_user_model()
if not User.objects.filter(email='aymanalslwi90@gmail.com').exists():
    try:
        User.objects.create_superuser('admin', 'aymanalslwi90@gmail.com', 'Ayman770622872#')
    except Exception as e:
        print('Could not create superuser:', e)
"

# Collect static files for production
python manage.py collectstatic --no-input
