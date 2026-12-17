@echo off
rem Botni to'xtatadi. Qayta yoqish: kompyuterni qayta yoqing yoki ORNATISH.bat
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
schtasks /End /TN TelegramPhotoBot >nul 2>&1
powershell -NoProfile -Command "Get-CimInstance Win32_Process | ? {($_.Name -eq 'cmd.exe' -and $_.CommandLine -like '*run.bat*') -or ($_.Name -eq 'python.exe' -and $_.CommandLine -like '*bot.py*')} | ForEach-Object {Stop-Process -Id $_.ProcessId -Force}"
echo Bot to'xtatildi.
pause
