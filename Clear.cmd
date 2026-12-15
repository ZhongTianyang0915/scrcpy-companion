@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Clear
if errorlevel 1 pause
