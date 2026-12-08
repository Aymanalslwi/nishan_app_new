@echo off
title Nishan Server
cd /d "%~dp0"

echo ===================================================
echo           NISHAN APP - SERVER LAUNCHER
echo ===================================================

echo [*] Checking PostgreSQL service (postgresql-x64-18)...
sc query "postgresql-x64-18" | find /i "RUNNING" >nul
if errorlevel 1 (
    echo [!] PostgreSQL is stopped. Requesting administrator permission to start it...
    powershell -NoProfile -Command "Start-Process sc.exe -ArgumentList 'start postgresql-x64-18' -Verb RunAs -Wait"
    echo [*] Waiting for PostgreSQL to finish starting up...
    timeout /t 6 /nobreak >nul
)

echo [*] Checking network IP address...
echo.

if exist "backend\.venv\Scripts\python.exe" (
    backend\.venv\Scripts\python.exe scripts\update_ip.py
)
if not exist "backend\.venv\Scripts\python.exe" (
    python scripts\update_ip.py
)

echo.
echo Starting Django Server on 0.0.0.0:3000...
echo Quit server with CTRL+C
echo.

cd /d "%~dp0backend"
if exist ".\.venv\Scripts\python.exe" (
    .\.venv\Scripts\python.exe manage.py runserver 0.0.0.0:3000
)
if not exist ".\.venv\Scripts\python.exe" (
    python manage.py runserver 0.0.0.0:3000
)

pause
