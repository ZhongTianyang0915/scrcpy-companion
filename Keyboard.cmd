@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Mode Keyboard
if errorlevel 1 pause
