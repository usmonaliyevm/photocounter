@echo off
rem Bot ishlayaptimi va logning oxiri
cd /d "%~dp0"
powershell -NoProfile -Command "$t=Get-ScheduledTask -TaskName TelegramPhotoBot -ErrorAction SilentlyContinue; if(-not $t){Write-Host 'Bot ornatilmagan. ORNATISH.bat ni bosing.' -F Red}else{$p=Get-CimInstance Win32_Process -Filter \"Name='python.exe'\" | ? {$_.CommandLine -like '*bot.py*'}; if($p){Write-Host 'Bot ISHLAYAPTI' -F Green}else{Write-Host 'Bot TOXTAGAN' -F Red}}; Write-Host ''; if(Test-Path bot.log){Get-Content bot.log -Tail 15 -Encoding UTF8}"
pause
