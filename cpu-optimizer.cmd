@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0cpu-optimizer.ps1" %*
exit /b %errorlevel%
