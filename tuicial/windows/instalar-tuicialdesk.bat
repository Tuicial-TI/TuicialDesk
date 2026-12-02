@echo off
:: Pede elevacao (UAC) e roda o instalar-tuicialdesk.ps1 da mesma pasta.
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar-tuicialdesk.ps1"
pause
