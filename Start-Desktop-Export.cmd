@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0desktop\Export-PolyZones.ps1" %*
if errorlevel 1 pause
