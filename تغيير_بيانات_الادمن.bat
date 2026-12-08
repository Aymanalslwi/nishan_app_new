@echo off
chcp 65001 >nul
title Nishan App - تغيير بيانات مدير الداشبورد

echo ===================================================
echo       لوحة تحكم نيشان - تغيير بيانات المدير
echo ===================================================
echo.

cd /d "%~dp0"
if exist "backend\.venv\Scripts\python.exe" (
    backend\.venv\Scripts\python.exe scripts\change_admin_credentials.py
) else (
    python scripts\change_admin_credentials.py
)

echo.
echo ===================================================
pause
exit
