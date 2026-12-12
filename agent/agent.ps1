# Gerry Command Station agent - local only 127.0.0.1:8766
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$configFile = Join-Path $root 'config.json'
$script:photoDir = Join-Path $env:USERPROFILE 'Documents\phone box'
if (Test-Path $configFile) { try { $cfg=Get-Content $configFile -Raw|ConvertFrom-Json; if ($cfg.photoDir) { $script:photoDir=$cfg.photoDir } } catch {} }
if (-not (Test-Path $script:photoDir)) { $script:photoDir = Join-Path $env:USERPROFILE 'Pictures\GerryCommandStation' }
New-Item -ItemType Directory -Force $script:photoDir | Out-Null
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://127.0.0.1:8766/')
$listener.Start()
Write-Host "Gerry Command Station en http://127.0.0.1:8766/ fotos: $script:photoDir"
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
      $names = @(Get-ChildItem $script:photoDir -File -Recurse | Where-Object { $_.Extension -match 'jpg|jpeg|png|webp|gif' } | ForEach-Object { $_.Name })
      $body = @{photos=$names; folder=$script:photoDir} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/photo') {
      $name = [IO.Path]::GetFileName($req.QueryString['name'])
      $file = (Get-ChildItem $script:photoDir -File -Recurse | Where-Object Name -eq $name | Select-Object -First 1).FullName
      $bytes = [IO.File]::ReadAllBytes($file)
      $res.ContentType = if ($name -match 'png$') {'image/png'} elseif ($name -match 'webp$') {'image/webp'} else {'image/jpeg'}
    } elseif ($path -eq '/choose-folder') {
      $picker = Join-Path $root 'picker.ps1'
      @'
Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.FolderBrowserDialog
$dlg.Description = 'Elige la carpeta de fotos para el porta retrato'
if ($dlg.ShowDialog() -eq 'OK') { $dlg.SelectedPath | Set-Content (Join-Path $PSScriptRoot 'folder.txt') }
'@ | Set-Content $picker
      Remove-Item (Join-Path $root 'folder.txt') -ErrorAction SilentlyContinue
      Start-Process powershell -ArgumentList '-STA','-NoProfile','-ExecutionPolicy','Bypass','-File',$picker -Wait
      if (Test-Path (Join-Path $root 'folder.txt')) {
        $script:photoDir = (Get-Content (Join-Path $root 'folder.txt') -Raw).Trim()
        @{photoDir=$script:photoDir} | ConvertTo-Json | Set-Content $configFile
      }
      $body = @{folder=$script:photoDir} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/spotify') {
      $action = $req.QueryString['action']; $q = $req.QueryString['q']
      Add-Type -AssemblyName System.Windows.Forms
      switch ($action) {
        'play_pause' { [System.Windows.Forms.SendKeys]::SendWait([char]179) }
        'next' { [System.Windows.Forms.SendKeys]::SendWait([char]176) }
        'prev' { [System.Windows.Forms.SendKeys]::SendWait([char]177) }
        'search' { Start-Process ("spotify:search:" + [uri]::EscapeDataString($q)) }
        'play_uri' { Start-Process $q; Start-Sleep 3; [System.Windows.Forms.SendKeys]::SendWait([char]179) }
        default { Start-Process 'spotify:' }
      }
      $body = @{ok=$true; action=$action} | ConvertTo-Json
      $bytes = [Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/theme') {
      $cfg=@{}; if(Test-Path $configFile){try{$cfg=Get-Content $configFile -Raw|ConvertFrom-Json}catch{}}
      $cfg | Add-Member -NotePropertyName theme -NotePropertyValue $req.QueryString['c'] -Force
      $cfg | Add-Member -NotePropertyName photoDir -NotePropertyValue $script:photoDir -Force
      $cfg | ConvertTo-Json | Set-Content $configFile
      $bytes=[Text.Encoding]::UTF8.GetBytes('{"ok":true}'); $res.ContentType='application/json'
    } elseif ($path -eq '/config.json') {
      $body='{}'; if(Test-Path $configFile){$body=Get-Content $configFile -Raw}
      $bytes=[Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/control') {
      Add-Type -AssemblyName System.Windows.Forms
      switch ($req.QueryString['command']) {
        'lock' { rundll32.exe user32.dll,LockWorkStation }
        'mute' { [System.Windows.Forms.SendKeys]::SendWait([char]173) }
        'screen_off' { (Add-Type '[DllImport("user32.dll")]public static extern int SendMessage(int h,int m,int w,int l);' -Name W -PassThru)::SendMessage(-1,0x0112,0xF170,2) }
        'shutdown' { shutdown /s /t 30 }
        'restart' { shutdown /r /t 30 }
      }
      $bytes=[Text.Encoding]::UTF8.GetBytes('{"ok":true}'); $res.ContentType='application/json'
    } elseif ($path -eq '/open') {
      $url=$req.QueryString['url']
      if ($url -match '^https://(makerworld\.com|gerrycreative\.github\.io|open\.spotify\.com|muse\.ai)') { Start-Process $url }
      $bytes=[Text.Encoding]::UTF8.GetBytes('{"ok":true}'); $res.ContentType='application/json'
    } elseif ($path -eq '/app') {
      switch ($req.QueryString['name']) {
        'Files' { Start-Process explorer.exe }
        'Browser' { Start-Process 'https://www.google.com' }
        'Calculator' { Start-Process calc.exe }
        'Settings' { Start-Process 'ms-settings:' }
        'Snip' { Start-Process 'ms-screenclip:' }
        'Task Manager' { Start-Process taskmgr.exe }
      }
      $bytes=[Text.Encoding]::UTF8.GetBytes('{"ok":true}'); $res.ContentType='application/json'
    } elseif ($path -eq '/now-playing') {
      # Sesion multimedia de Windows, igual que PhoneBox: titulo/artista de Spotify en la PC
      $body='{"title":"","artist":""}'
      try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $mgr=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]::RequestAsync().GetAwaiter().GetResult()
        $session=$mgr.GetCurrentSession()
        if($session){$props=$session.TryGetMediaPropertiesAsync().GetAwaiter().GetResult();$body=@{title=$props.Title;artist=$props.Artist;album=$props.AlbumTitle}|ConvertTo-Json}
      } catch {}
      $bytes=[Text.Encoding]::UTF8.GetBytes($body); $res.ContentType='application/json'
    } elseif ($path -eq '/avatar.mp4') {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'avatar.mp4')); $res.ContentType='video/mp4'
    } else {
      $bytes = [IO.File]::ReadAllBytes((Join-Path $root 'index.html')); $res.ContentType='text/html; charset=utf-8'
    }
    $res.Headers.Add('Cache-Control','no-store')
    $res.OutputStream.Write($bytes,0,$bytes.Length)
  } catch { $res.StatusCode=500 }
  $res.Close()
}
