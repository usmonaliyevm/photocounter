# Botni Windows'da 24/7 ishlaydigan qilib o'rnatish.
# Odatda buni o'zingiz ochmaysiz: papkadagi O'RNATISH.bat ni ikki marta bosing (u admin huquqini o'zi so'raydi).
#
# Nima qiladi:
#  1. Python 3.12 bo'lmasa o'rnatadi (winget yoki python.org dan)
#  2. venv yaratib kutubxonalarni o'rnatadi
#  3. Task Scheduler'da "TelegramPhotoBot" vazifasini yaratadi: kompyuter yoqilishi bilan
#     (hech kim kirmasa ham) ishga tushadi, yiqilsa 1 daqiqada qayta ishga tushadi
#  4. Zaryadda turganda noutbuk uxlamasin, qopqoq yopilsa ham
#  5. Botni ishga tushirib, logdan tekshiradi

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$bat  = Join-Path $root "deploy\windows\run.bat"
$name = "TelegramPhotoBot"
Set-Location $root

function Step($t) { Write-Host ""; Write-Host "==> $t" -ForegroundColor Cyan }
function Fail($t) { Write-Host ""; Write-Host "XATO: $t" -ForegroundColor Red; Read-Host "Yopish uchun Enter"; exit 1 }

# --- 0. Tekshiruvlar ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Fail "Admin huquqi kerak. O'RNATISH.bat ni ishga tushiring." }
if (-not (Test-Path (Join-Path $root ".env"))) { Fail ".env fayli topilmadi: $root (Mac'dan ko'chiring)" }
if (-not (Test-Path (Join-Path $root "data.db"))) {
    Write-Host "Diqqat: data.db yo'q, bot bo'sh baza bilan boshlaydi." -ForegroundColor Yellow
}

# --- 1. Python 3.12 ---
# 3.12 aniq tanlangan: requirements.txt dagi versiyalar eng yangi Python'da o'rnatilmasligi mumkin.
function Find-Python {
    $cands = @(
        "$env:ProgramFiles\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
    )
    foreach ($c in $cands) { if (Test-Path $c) { return $c } }
    try { $p = & py -3.12 -c "import sys; print(sys.executable)" 2>$null; if ($LASTEXITCODE -eq 0 -and $p) { return $p.Trim() } } catch {}
    return $null
}

Step "Python 3.12 tekshirilmoqda"
$py = Find-Python
if (-not $py) {
    Write-Host "Python 3.12 topilmadi, o'rnatilmoqda (bir necha daqiqa)..."
    $ok = $false
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        & winget install -e --id Python.Python.3.12 --scope machine --silent `
            --accept-package-agreements --accept-source-agreements
        $py = Find-Python; $ok = [bool]$py
    }
    if (-not $ok) {
        $url = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe"
        $exe = Join-Path $env:TEMP "python-3.12-setup.exe"
        Write-Host "python.org dan yuklanmoqda: $url"
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $exe -UseBasicParsing
        Start-Process -FilePath $exe -Wait -ArgumentList "/quiet InstallAllUsers=1 PrependPath=1 Include_test=0 Include_launcher=1"
        $py = Find-Python
    }
    if (-not $py) { Fail "Python o'rnatilmadi. https://www.python.org/downloads/ dan 3.12 ni qo'lda o'rnatib, qayta urinib ko'ring." }
}
Write-Host "Python: $py"

# --- 2. venv va kutubxonalar ---
Step "Kutubxonalar o'rnatilmoqda"
Stop-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { ($_.Name -eq "cmd.exe" -and $_.CommandLine -like "*run.bat*") -or
                   ($_.Name -eq "python.exe" -and $_.CommandLine -like "*bot.py*") } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$venvPy = Join-Path $root "venv\Scripts\python.exe"
if (Test-Path $venvPy) {
    $ver = & $venvPy -c "import sys; print('%d.%d' % sys.version_info[:2])"
    if ($ver -ne "3.12") { Remove-Item -Recurse -Force (Join-Path $root "venv") }
}
if (-not (Test-Path $venvPy)) { & $py -m venv (Join-Path $root "venv"); if ($LASTEXITCODE) { Fail "venv yaratilmadi" } }
& $venvPy -m pip install -q --upgrade pip
& $venvPy -m pip install -q -r (Join-Path $root "requirements.txt")
if ($LASTEXITCODE) { Fail "Kutubxonalar o'rnatilmadi (internetni tekshiring)" }
& $venvPy -c "import aiogram, aiosqlite, PIL, dotenv, telethon; print('Kutubxonalar OK')"
if ($LASTEXITCODE) { Fail "Kutubxonalar import qilinmadi" }

# --- 3. Task Scheduler ---
Step "Avtomatik ishga tushish sozlanmoqda"
$action    = New-ScheduledTaskAction -Execute "cmd.exe" -Argument "/c `"$bat`"" -WorkingDirectory $root
$trigger   = New-ScheduledTaskTrigger -AtStartup
$trigger.Delay = "PT30S"   # internet ulanishiga vaqt
$settings  = New-ScheduledTaskSettingsSet `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
# SYSTEM: hech kim tizimga kirmasa ham ishlaydi, parol so'ramaydi, oyna chiqmaydi
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest

Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -Principal $principal | Out-Null

# --- 4. Quvvat sozlamalari (faqat zaryadda) ---
Step "Uyqu rejimi o'chirilmoqda (zaryadda)"
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0   # qopqoq yopilsa: hech narsa
powercfg /setactive SCHEME_CURRENT

# --- 5. Ishga tushirish va tekshirish ---
Step "Bot ishga tushirilmoqda"
$log = Join-Path $root "bot.log"
$before = if (Test-Path $log) { (Get-Item $log).Length } else { 0 }
Start-ScheduledTask -TaskName $name
$started = $false
for ($i = 0; $i -lt 45; $i++) {
    Start-Sleep -Seconds 2
    if (Test-Path $log) {
        $fs = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite')
        $fs.Seek($before, 'Begin') | Out-Null
        $new = (New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)).ReadToEnd(); $fs.Close()
        if ($new -match "Bot ishga tushdi") { $started = $true; break }
        if ($new -match "Traceback|Error|Conflict") { break }
    }
}
Write-Host ""
if ($started) {
    Write-Host "TAYYOR! Bot ishlayapti. Telegram'da /bugun yozib tekshiring." -ForegroundColor Green
    Write-Host "Kompyuter qayta yoqilsa ham bot o'zi ishga tushadi."
} else {
    Write-Host "Bot ishga tushganini tasdiqlay olmadim. Logning oxiri:" -ForegroundColor Yellow
    if (Test-Path $log) { Get-Content $log -Tail 20 -Encoding UTF8 }
}
Write-Host ""
Write-Host "Log:        $log"
Write-Host "Holat:      HOLAT.bat"
Write-Host "To'xtatish: TOXTATISH.bat"
Read-Host "Yopish uchun Enter"
