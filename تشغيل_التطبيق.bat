@echo off
title Nishan App - تشغيل التطبيق
echo [*] Updating network address...
python scripts/update_ip.py
echo.
echo [*] Checking for connected devices...
cd frontend
call flutter devices
echo.
echo [*] Launching Application...
call flutter run
pause

