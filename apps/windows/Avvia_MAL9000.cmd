@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Trova_MAL9000.ps1"
if errorlevel 1 (
  echo.
  echo Avvio non riuscito. Consulta LEGGIMI.txt nella stessa cartella.
  pause
)
