@echo off
title Nishan App - استخراج ملف APK
echo ======================================
echo    NISHAN APP - BUILDING APK (RELEASE)
echo ======================================
echo.
powershell -ExecutionPolicy Bypass -File "scripts\build_apk.ps1"
pause
