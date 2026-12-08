@echo off
chcp 65001 >nul
title Nishan App - تحديث السيرفر

echo ===================================================
echo       Nishan App - Auto Server Update Tool
echo ===================================================
echo [*] Starting VPS deployment...
echo.

cd /d "%~dp0"
if exist "backend\.venv\Scripts\python.exe" (
    backend\.venv\Scripts\python.exe scripts\deploy_vps.py
) else (
    python scripts\deploy_vps.py
)

echo.
echo ===================================================
pause
exit
