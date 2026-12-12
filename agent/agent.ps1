# Gerry Command Station agent - local only 127.0.0.1:8766
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://127.0.0.1:8766/')
$listener.Start()
Write-Host 'Gerry Command Station en http://127.0.0.1:8766/'
while ($listener.IsListening) {
  $ctx = $listener.GetContext(); $req = $ctx.Request; $res = $ctx.Response
  try {
    if ($req.Url.AbsolutePath -eq '/metrics.json') {
      $os = Get-CimInstance Win32_OperatingSystem
      $ram = [math]::Round(100 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize * 100))
      $body = @{time=(Get-Date -Format 'HH:mm'); ram_pct=$ram; cpu_temp=$null; gpu_temp=$null; fps=$null} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($req.Url.AbsolutePath -eq '/avatar.mp4') {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'avatar.mp4')); $res.ContentType='video/mp4'
    } else {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'index.html')); $res.ContentType='text/html; charset=utf-8'
    }
    $res.OutputStream.Write($bytes,0,$bytes.Length)
  } catch { $res.StatusCode=500 }
  $res.Close()
}
