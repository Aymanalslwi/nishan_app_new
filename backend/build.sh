#!/usr/bin/env bash
# exit on error
set -o errexit

pip install -r requirements.txt

# Run migrations to ensure database schema is up-to-date
python manage.py migrate

# Create the admin user safely if it doesn't exist
python manage.py shell -c "from api.models import User; u = User.objects.filter(email='aymanalslwi90@gmail.com').first(); (not u) and User.objects.create_superuser('admin', 'aymanalslwi90@gmail.com', 'Ayman770622872#')"

# Collect static files for production
python manage.py collectstatic --no-input
