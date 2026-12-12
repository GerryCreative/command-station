# Gerry Command Station - instalador estilo PhoneBox
# PowerShell normal, NO administrador:
# irm https://raw.githubusercontent.com/GerryCreative/command-station/main/setup.ps1 | iex
$ErrorActionPreference='Stop'
$base='https://github.com/GerryCreative/command-station/releases/latest/download'
$raw='https://raw.githubusercontent.com/GerryCreative/command-station/main'
$dir="$env:LOCALAPPDATA\GerryCommandStation"
New-Item -ItemType Directory -Force $dir | Out-Null
Write-Host 'Descargando Gerry Command Station...' -ForegroundColor Cyan
Invoke-WebRequest "$base/command-station.apk" -OutFile "$dir\command-station.apk"
Invoke-WebRequest "$base/SHA256SUMS.txt" -OutFile "$dir\SHA256SUMS.txt"
$expected=((Get-Content "$dir\SHA256SUMS.txt" -Raw) -split '\s+')[0].ToLower()
$actual=(Get-FileHash "$dir\command-station.apk" -Algorithm SHA256).Hash.ToLower()
if ($expected -ne $actual) { throw "Hash no coincide. No instalo nada. Esperado $expected, obtenido $actual" }
Write-Host 'Hash verificado.' -ForegroundColor Green
Invoke-WebRequest "$raw/index.html" -OutFile "$dir\index.html"
Invoke-WebRequest "$raw/avatar.mp4" -OutFile "$dir\avatar.mp4"
Invoke-WebRequest "$raw/agent/agent.ps1" -OutFile "$dir\agent.ps1"
$adb=Get-Command adb -ErrorAction SilentlyContinue
if (-not $adb) { Write-Host 'Falta ADB. Instala Android Platform Tools y vuelve a correr la linea.' -ForegroundColor Yellow; Start-Process 'https://developer.android.com/tools/releases/platform-tools'; return }
adb devices
Write-Host 'Instalando app en el cel viejo por USB...'
adb install -r "$dir\command-station.apk"
adb reverse tcp:8766 tcp:8766
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"$dir\agent.ps1"
Start-Sleep 2
Start-Process 'http://127.0.0.1:8766/'
Write-Host 'Listo. Abre Command Station en el cel viejo.' -ForegroundColor Green
