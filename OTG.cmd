@echo off
if exist "%~dp0QuietStart.exe" (
    start "" "%~dp0QuietStart.exe" OTG
    exit /b
)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode OTG
if errorlevel 1 pause
