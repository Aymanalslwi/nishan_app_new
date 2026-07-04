@echo off
cd /d "%~dp0"
if exist .venv\Scripts\python.exe (
    echo Using .venv virtual environment...
    .venv\Scripts\python.exe run_backend_prep.py
) else if exist venv\Scripts\python.exe (
    echo Using venv virtual environment...
    venv\Scripts\python.exe run_backend_prep.py
) else (
    echo [WARNING] Virtual environment python.exe not found! Trying system python...
    python run_backend_prep.py
)
pause
