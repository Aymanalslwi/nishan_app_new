@echo off
title NISHAN APP - Sync Prices
echo ========================================================
echo        NISHAN APP - Sync Prices from Mega Center
echo ========================================================
echo.
echo Connecting to Render server to update prices...
echo.

curl -w "\nHTTP Status: %%{http_code}\n" -s "https://nishan-app-new.onrender.com/api/sync-prices?secret=nishan-secret-sync-12345"

echo.
echo ========================================================
echo.
pause
