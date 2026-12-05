@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Trova_MAL9000.ps1" -Language en
if errorlevel 1 (
  echo Launch failed. See README_EN.txt in this folder.
  pause
)
