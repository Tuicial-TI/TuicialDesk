@echo off
:: Gera o Instalar-TuicialDesk.exe (um arquivo so, com a senha da TI dentro) na area de trabalho.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0gerar-instalador-unico.ps1"
pause
