@echo off
if exist "%~dp0QuietStart.exe" (
    start "" "%~dp0QuietStart.exe" Keyboard
    exit /b
)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Keyboard
if errorlevel 1 pause
