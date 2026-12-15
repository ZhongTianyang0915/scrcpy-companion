@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Configure
if errorlevel 1 pause
