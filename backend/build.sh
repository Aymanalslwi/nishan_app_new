#!/usr/bin/env bash
# exit on error
set -o errexit

pip install -r requirements.txt

python fix_api_seed_fixture.py
python manage.py migrate
python manage.py loaddata api_seed.json

python manage.py shell -c "from django.contrib.auth import get_user_model; User = get_user_model(); User.objects.filter(username='admin').exists() or User.objects.create_superuser('admin', 'hsabshkhsy90@gmail.com', 'NishanAdmin2026!', is_admin=True)"
python manage.py shell -c "from api.models import User; u = User.objects.filter(username='admin').first() or User(username='admin', email='hsabshkhsy90@gmail.com'); u.set_password('NishanAdmin2026!'); u.is_admin = True; u.save()"

python auto_fix_media_paths.py
python manage.py collectstatic --no-input
