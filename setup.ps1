# Gerry Command Station - instalador estilo PhoneBox
# PowerShell normal, NO administrador, cel viejo por USB con depuracion USB autorizada:
#   irm https://raw.githubusercontent.com/GerryCreative/command-station/main/setup.ps1 | iex
# Seguridad: descarga solo del repo de Gerry, verifica SHA-256 antes de ejecutar
# cualquier cosa, y si los hashes aun no estan publicados, se detiene (fail-closed).
$ErrorActionPreference = 'Stop'
$Repo = 'GerryCreative/command-station'
$Version = 'v1.0.0'
# TODO al publicar el Release: pegar aqui los SHA-256 reales de la APK y del agente.
$ApkSha256 = ''
$AgentSha256 = ''
if (-not $ApkSha256 -or -not $AgentSha256) {
    throw 'Release aun no publicado con hashes verificados. No instalo nada sin verificar.'
}
$Dir = Join-Path $env:LOCALAPPDATA 'GerryCommandStation'
New-Item -ItemType Directory -Force $Dir | Out-Null
function Get-Verified($Name, $Sha) {
    $Out = Join-Path $Dir $Name
    Invoke-WebRequest "https://github.com/$Repo/releases/download/$Version/$Name" -OutFile $Out
    if ((Get-FileHash $Out -Algorithm SHA256).Hash -ne $Sha) { Remove-Item $Out; throw "Hash no coincide: $Name" }
    $Out
}
$Apk = Get-Verified 'command-station.apk' $ApkSha256
$AgentZip = Get-Verified 'agent.zip' $AgentSha256
Expand-Archive $AgentZip $Dir -Force
$Adb = (Get-Command adb -ErrorAction SilentlyContinue).Source
if (-not $Adb) { throw 'Falta ADB (Android platform-tools). Instalalo y vuelve a correr esto.' }
& $Adb wait-for-device
& $Adb install -r $Apk
& $Adb reverse tcp:8766 tcp:8766
# Agente local: solo 127.0.0.1, sin puertos publicos. PIN en %USERPROFILE%\.gerry-command-station
Start-Process python -ArgumentList (Join-Path $Dir 'agent\agent.py') -WindowStyle Hidden
Start-Sleep 2
Start-Process 'http://127.0.0.1:8766'
Write-Host 'Listo. El panel ya vive en el cel viejo; el PIN de control esta en tu PC.'
