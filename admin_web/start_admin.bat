@echo off
setlocal
title Smart Bus Admin
cd /d "%~dp0"

set "VENV_PY=venv\Scripts\python.exe"

if not exist "%VENV_PY%" (
    echo [admin_web] Virtual environment not found, creating it...
    where py >nul 2>nul
    if errorlevel 1 (
        python -m venv venv
    ) else (
        py -3 -m venv venv
    )
    if errorlevel 1 goto :setup_error

    echo [admin_web] Installing dependencies...
    "%VENV_PY%" -m pip install --upgrade pip
    "%VENV_PY%" -m pip install -r requirements.txt
    if errorlevel 1 goto :setup_error
)

if not exist ".env" (
    echo [admin_web] WARNING: .env not found.
    echo [admin_web] Copy .env.example to .env and fill in the Firebase values.
    echo.
)

echo [admin_web] Starting at http://127.0.0.1:5000
echo [admin_web] Press Ctrl+C to stop.
echo.

rem Open the login page a few seconds after the server starts.
start "" /min cmd /c "timeout /t 4 >nul & explorer http://127.0.0.1:5000"

"%VENV_PY%" app.py
goto :eof

:setup_error
echo.
echo [admin_web] Setup failed. Check the messages above.
pause
exit /b 1
