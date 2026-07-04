@echo off
title Nishan App - تشغيل السيرفر
echo [*] Updating network address...
python scripts/update_ip.py
echo.
echo [*] Starting Django Server on 0.0.0.0:3000...
cd backend
call .\.venv\Scripts\activate.bat
python manage.py runserver 0.0.0.0:3000
pause
