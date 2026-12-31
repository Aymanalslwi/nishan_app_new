#!/usr/bin/env bash
# Exit on error
set -o errexit

pip install --upgrade pip
pip install -r requirements.txt

# Collect static files for WhiteNoise
python manage.py collectstatic --no-input

# Apply database migrations on PostgreSQL
python manage.py migrate --no-input

# Sync official game icons from media/games/official/
python manage.py sync_official_game_icons || true

# Optionally bootstrap initial admin user via environment variables (no hardcoded passwords!)
if [ -n "$ADMIN_PASSWORD" ]; then
python manage.py shell -c "
import os
from django.contrib.auth import get_user_model
User = get_user_model()
username = os.environ.get('ADMIN_USERNAME', 'admin')
email = os.environ.get('ADMIN_EMAIL', 'aymanalslwi90@gmail.com')
password = os.environ.get('ADMIN_PASSWORD')
if password and not User.objects.filter(username=username).exists() and not User.objects.filter(email=email).exists():
    User.objects.create_superuser(username=username, email=email, password=password)
    print('Superuser created successfully.')
"
fi
