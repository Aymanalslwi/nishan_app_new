#!/bin/bash
set -e

echo "=== 1. Setting up 2GB Swap Memory ==="
if [ ! -f /swapfile ]; then
    fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo "=== 2. Installing System Packages ==="
export DEBIAN_FRONTEND=noninteractive
apt update
apt install -y python3-pip python3-venv python3-dev libpq-dev postgresql postgresql-contrib nginx git curl

echo "=== 3. Configuring PostgreSQL ==="
systemctl start postgresql
systemctl enable postgresql
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname = 'nishan_db'" | grep -q 1 || sudo -u postgres psql -c "CREATE DATABASE nishan_db;"
sudo -u postgres psql -tc "SELECT 1 FROM pg_roles WHERE rolname = 'nishan_user'" | grep -q 1 || sudo -u postgres psql -c "CREATE USER nishan_user WITH PASSWORD 'NishanPass2026!';"
sudo -u postgres psql -c "ALTER ROLE nishan_user SET client_encoding TO 'utf8';"
sudo -u postgres psql -c "ALTER ROLE nishan_user SET default_transaction_isolation TO 'read committed';"
sudo -u postgres psql -c "ALTER ROLE nishan_user SET timezone TO 'UTC';"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE nishan_db TO nishan_user;"
sudo -u postgres psql -d nishan_db -c "GRANT ALL ON SCHEMA public TO nishan_user;"

echo "=== 4. Cloning / Updating Repository ==="
mkdir -p /var/www
cd /var/www
if [ -d "/var/www/nishan" ]; then
    cd /var/www/nishan
    git fetch origin main
    git reset --hard origin/main
else
    git clone https://github.com/Aymanalslwi/nishan_app_new.git nishan
    cd /var/www/nishan
fi

echo "=== 5. Setting up Python Virtual Environment ==="
cd /var/www/nishan/backend
if [ ! -d "venv" ]; then
    python3 -m venv venv
fi
./venv/bin/pip install --upgrade pip
./venv/bin/pip install -r requirements.txt gunicorn psycopg2-binary dj-database-url

echo "=== 6. Configuring Environment (.env) ==="
cat << 'EOF' > /var/www/nishan/backend/.env
DATABASE_URL=postgresql://nishan_user:NishanPass2026!@localhost:5432/nishan_db
DEBUG=False
SECRET_KEY=django-insecure-nishan-production-key-2026
ALLOWED_HOSTS=*
EOF

echo "=== 7. Migrating Database and Collecting Static Files ==="
./venv/bin/python manage.py migrate
./venv/bin/python manage.py collectstatic --noinput

echo "=== 8. Creating Gunicorn Service ==="
cat << 'EOF' > /etc/systemd/system/nishan.service
[Unit]
Description=Gunicorn daemon for Nishan Django App
After=network.target

[Service]
User=root
Group=www-data
WorkingDirectory=/var/www/nishan/backend
Environment="DATABASE_URL=postgresql://nishan_user:NishanPass2026!@localhost:5432/nishan_db"
ExecStart=/var/www/nishan/backend/venv/bin/gunicorn --access-logfile - --workers 2 --bind 127.0.0.1:8000 nishan_project.wsgi:application
Restart=always

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl restart nishan
systemctl enable nishan

echo "=== 9. Configuring Nginx ==="
cat << 'EOF' > /etc/nginx/sites-available/nishan
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    location = /favicon.ico { access_log off; log_not_found off; }
    
    location /static/ {
        alias /var/www/nishan/backend/staticfiles/;
    }

    location /media/ {
        alias /var/www/nishan/backend/media/;
    }

    location /app-ads.txt {
        alias /var/www/nishan/backend/app-ads.txt;
    }

    location / {
        include proxy_params;
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/*
ln -sf /etc/nginx/sites-available/nishan /etc/nginx/sites-enabled/nishan
nginx -t
systemctl restart nginx

echo "======================================================="
echo "🎉 ALL DONE! NISHAN SERVER IS 100% OPERATIONAL & LIVE!"
echo "======================================================="
