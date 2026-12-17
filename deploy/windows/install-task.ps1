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
$ProgressPreference = "SilentlyContinue"   # yuklab olishni juda sekinlashtirmasin
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$bat  = Join-Path $root "deploy\windows\run.bat"
$name = "TelegramPhotoBot"
Set-Location $root

# Hamma narsa install.log ga ham yoziladi: xato bo'lsa shu faylni yuboring
try { Start-Transcript -Path (Join-Path $root "install.log") -Force | Out-Null } catch {}

function Step($t) { Write-Host ""; Write-Host "==> $t" -ForegroundColor Cyan }
function Fail($t) {
    Write-Host ""; Write-Host "XATO: $t" -ForegroundColor Red
    Write-Host "To'liq log: $root\install.log"
    try { Stop-Transcript | Out-Null } catch {}
    Read-Host "Yopish uchun Enter"; exit 1
}
# Kutilmagan xato bo'lsa ham oyna yopilib ketmasin
trap { Fail ("Kutilmagan xato: " + $_.Exception.Message + "`n" + $_.InvocationInfo.PositionMessage) }

# --- 0. Tekshiruvlar ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Fail "Admin huquqi kerak. ORNATISH.bat ni ishga tushiring." }
if (-not (Test-Path (Join-Path $root ".env"))) { Fail ".env fayli topilmadi: $root (Mac'dan ko'chiring)" }
if (-not (Test-Path (Join-Path $root "data.db"))) {
    Write-Host "Diqqat: data.db yo'q, bot bo'sh baza bilan boshlaydi." -ForegroundColor Yellow
}

# --- 1. Python ---
# Mos versiyalar: 3.10 - 3.13 (requirements.txt dagi kutubxonalar 3.14+ ga hali tayyor emas).
# Avval 3.12 qidiriladi, bo'lmasa mavjud boshqa mos versiya, bo'lmasa 3.12 o'rnatiladi.
$goodVersions = @("3.12", "3.13", "3.11", "3.10")

function Test-Py($exe) {
    if (-not $exe -or -not (Test-Path $exe)) { return $null }
    try {
        $v = & $exe -c "import sys; print('%d.%d' % sys.version_info[:2])" 2>$null
        if ($LASTEXITCODE -eq 0 -and $goodVersions -contains "$v".Trim()) { return $exe }
    } catch {}
    return $null
}

function Find-Python {
    foreach ($v in $goodVersions) {
        $n = $v.Replace(".", "")
        $cands = @(
            "$env:ProgramFiles\Python$n\python.exe",
            "${env:ProgramFiles(x86)}\Python$n\python.exe",
            "$env:LOCALAPPDATA\Programs\Python\Python$n\python.exe",
            "C:\Python$n\python.exe"
        )
        # Boshqa foydalanuvchilar papkasiga o'rnatilgan bo'lsa ham
        Get-ChildItem "C:\Users\*\AppData\Local\Programs\Python\Python$n\python.exe" -ErrorAction SilentlyContinue |
            ForEach-Object { $cands += $_.FullName }
        foreach ($c in $cands) { $r = Test-Py $c; if ($r) { return $r } }
        foreach ($launcher in @("py", "$env:windir\py.exe", "$env:LOCALAPPDATA\Programs\Python\Launcher\py.exe")) {
            try {
                $p = & $launcher "-$v" -c "import sys; print(sys.executable)" 2>$null
                if ($LASTEXITCODE -eq 0 -and $p) { $r = Test-Py "$p".Trim(); if ($r) { return $r } }
            } catch {}
        }
    }
    return $null
}

function Get-File($url, $out) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try { Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing; if ((Get-Item $out).Length -gt 1MB) { return $true } }
    catch { Write-Host "Invoke-WebRequest ishlamadi: $($_.Exception.Message)" -ForegroundColor Yellow }
    if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
        & curl.exe -L --fail -o $out $url
        if ($LASTEXITCODE -eq 0 -and (Test-Path $out) -and (Get-Item $out).Length -gt 1MB) { return $true }
        Write-Host "curl ham ishlamadi" -ForegroundColor Yellow
    }
    try { Start-BitsTransfer -Source $url -Destination $out; if ((Get-Item $out).Length -gt 1MB) { return $true } }
    catch { Write-Host "BITS ham ishlamadi: $($_.Exception.Message)" -ForegroundColor Yellow }
    return $false
}

Step "Python tekshirilmoqda"
$py = Find-Python
if (-not $py) {
    Write-Host "Mos Python topilmadi, 3.12 o'rnatilmoqda (bir necha daqiqa)..."

    # 1-usul: winget
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Host "winget orqali..."
        try {
            & winget install -e --id Python.Python.3.12 --scope machine --silent `
                --accept-package-agreements --accept-source-agreements --disable-interactivity
            Write-Host "winget natijasi: $LASTEXITCODE"
        } catch { Write-Host "winget xatosi: $($_.Exception.Message)" -ForegroundColor Yellow }
        $py = Find-Python
    } else { Write-Host "winget yo'q, o'tkazib yuborildi." }

    # 2-usul: python.org o'rnatuvchisi (avval hamma uchun, bo'lmasa faqat shu foydalanuvchi uchun)
    if (-not $py) {
        $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "amd64" }
        $url = "https://www.python.org/ftp/python/3.12.10/python-3.12.10-$arch.exe"
        $exe = Join-Path $env:TEMP "python-3.12.10-setup.exe"
        Write-Host "python.org dan yuklanmoqda: $url"
        if (-not (Get-File $url $exe)) { Fail "Python yuklab olinmadi. Internetni tekshiring yoki $url ni brauzerda ochib qo'lda o'rnating." }
        foreach ($mode in @("InstallAllUsers=1", "InstallAllUsers=0")) {
            $ilog = Join-Path $root "python_install.log"
            Write-Host "O'rnatilmoqda ($mode)..."
            $proc = Start-Process -FilePath $exe -Wait -PassThru `
                -ArgumentList "/quiet $mode PrependPath=1 Include_test=0 Include_launcher=1 /log `"$ilog`""
            Write-Host "O'rnatuvchi natijasi: $($proc.ExitCode)"
            if ($proc.ExitCode -eq 1618) { Fail "Boshqa dastur o'rnatilmoqda (Windows Update?). Tugashini kutib, ORNATISH.bat ni qayta bosing." }
            $py = Find-Python
            if ($py) { break }
        }
    }
    if (-not $py) {
        Fail ("Python o'rnatilmadi. Qo'lda o'rnating: https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe`n" +
              "  - birinchi oynada 'Add python.exe to PATH' belgisini qo'ying, 'Install Now' bosing`n" +
              "  - keyin ORNATISH.bat ni qayta bosing`n" +
              "  Yoki install.log va python_install.log fayllarini yuboring.")
    }
}
$pyVer = (& $py -c "import sys; print('%d.%d' % sys.version_info[:2])").Trim()
Write-Host "Python: $py ($pyVer)"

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
    if ($LASTEXITCODE -ne 0 -or "$ver".Trim() -ne $pyVer) { Remove-Item -Recurse -Force (Join-Path $root "venv") }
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
try { Stop-Transcript | Out-Null } catch {}
Read-Host "Yopish uchun Enter"
