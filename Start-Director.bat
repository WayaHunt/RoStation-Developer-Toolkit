@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel% equ 0 (
    py -3 mcp\director_app.py
) else (
    python mcp\director_app.py
)
pause
