@echo off
rem Botni Windows'da 24/7 ishlaydigan qilib o'rnatadi. Ikki marta bosing.
net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Admin huquqi so'ralmoqda...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0deploy\windows\install-task.ps1"
if %errorlevel% neq 0 pause
