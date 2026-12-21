@echo off
if exist "%~dp0QuietStart.exe" (
    start "" "%~dp0QuietStart.exe" Clear
    exit /b
)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Clear
if errorlevel 1 pause
