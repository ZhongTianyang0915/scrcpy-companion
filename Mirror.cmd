@echo off
if exist "%~dp0QuietStart.exe" (
    start "" "%~dp0QuietStart.exe" Mirror
    exit /b
)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Mirror
if errorlevel 1 pause
