# Gerry Command Station agent - local only 127.0.0.1:8766
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$photoDir = Join-Path $env:USERPROFILE 'Documents\phone box'
if (-not (Test-Path $photoDir)) { $photoDir = Join-Path $env:USERPROFILE 'Pictures\GerryCommandStation' }
New-Item -ItemType Directory -Force $photoDir | Out-Null
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://127.0.0.1:8766/')
$listener.Start()
Write-Host "Gerry Command Station en http://127.0.0.1:8766/ fotos: $photoDir"
while ($listener.IsListening) {
  $ctx = $listener.GetContext(); $req = $ctx.Request; $res = $ctx.Response
  try {
    $path = $req.Url.AbsolutePath
    if ($path -eq '/metrics.json') {
      $os = Get-CimInstance Win32_OperatingSystem
      $ram = [math]::Round(100 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize * 100))
      $body = @{time=(Get-Date -Format 'HH:mm'); ram_pct=$ram; cpu_temp=$null; gpu_temp=$null; fps=$null} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/photos.json') {
      $names = @(Get-ChildItem $photoDir -File -Recurse | Where-Object { $_.Extension -match 'jpg|jpeg|png|webp|gif' } | ForEach-Object { $_.Name })
      $body = @{photos=$names; folder=$photoDir} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/photo') {
      $name = [IO.Path]::GetFileName($req.QueryString['name'])
      $file = (Get-ChildItem $photoDir -File -Recurse | Where-Object Name -eq $name | Select-Object -First 1).FullName
      $bytes = [IO.File]::ReadAllBytes($file)
      $res.ContentType = if ($name -match 'png$') {'image/png'} elseif ($name -match 'webp$') {'image/webp'} else {'image/jpeg'}
    } elseif ($path -eq '/avatar.mp4') {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'avatar.mp4')); $res.ContentType='video/mp4'
    } else {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'index.html')); $res.ContentType='text/html; charset=utf-8'
    }
    $res.OutputStream.Write($bytes,0,$bytes.Length)
  } catch { $res.StatusCode=500 }
  $res.Close()
}
