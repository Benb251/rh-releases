param(
  [switch]$NoStart,
  [switch]$NoBrowser,
  [switch]$SkipSync,
  [string]$ZipUrl = "https://github.com/Benb251/rh-releases/releases/latest/download/ch-local-setup-v2.0.15.zip"
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Info($msg) { Write-Host "[*] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[+] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[!] $msg" -ForegroundColor Yellow }

function Download-FileWithResume([string]$Url, [string]$OutFile) {
  $partFile = "$OutFile.part"
  $maxAttempts = 3
  for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
    $existing = 0L
    if (Test-Path -LiteralPath $partFile) {
      $existing = (Get-Item -LiteralPath $partFile).Length
    }
    $req = $null
    $resp = $null
    $respStream = $null
    $fs = $null
    try {
      $req = [System.Net.HttpWebRequest]::Create($Url)
      $req.Method = 'GET'
      $req.UserAgent = 'ch-local-installer/2.0.15'
      $req.Timeout = 120000
      $req.ReadWriteTimeout = 120000
      $req.AllowAutoRedirect = $true
      if ($existing -gt 0) {
        $req.AddRange([int64]$existing)
      }
      $resp = [System.Net.HttpWebResponse]$req.GetResponse()
      $status = [int]$resp.StatusCode
      $mode = if ($status -eq 206 -and $existing -gt 0) { [System.IO.FileMode]::Append } else { [System.IO.FileMode]::Create }
      $respStream = $resp.GetResponseStream()
      $fs = New-Object System.IO.FileStream($partFile, $mode, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
      $buf = New-Object byte[] 65536
      while (($read = $respStream.Read($buf, 0, $buf.Length)) -gt 0) {
        $fs.Write($buf, 0, $read)
      }
      $fs.Flush()
      $fs.Close(); $fs = $null
      $respStream.Close(); $respStream = $null
      $resp.Close(); $resp = $null
      if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue }
      Move-Item -LiteralPath $partFile -Destination $OutFile -Force
      return
    } catch {
      if ($fs) { try { $fs.Close() } catch {} }
      if ($respStream) { try { $respStream.Close() } catch {} }
      if ($resp) { try { $resp.Close() } catch {} }
      $ex = $_.Exception
      if ($ex -is [System.Net.WebException] -and $ex.Response) {
        $code = [int]([System.Net.HttpWebResponse]$ex.Response).StatusCode
        if ($code -eq 416) {
          Remove-Item -LiteralPath $partFile -Force -ErrorAction SilentlyContinue
        }
      }
      if ($attempt -ge $maxAttempts) {
        throw
      }
      Write-Warn "Tai file bi gian doan (lan $attempt/$maxAttempts): $($_.Exception.Message). Thu lai sau 2s..."
      Start-Sleep -Seconds 2
    }
  }
}

$InstallDir = Join-Path $env:LOCALAPPDATA 'ch-local'
$StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup'
$OldStartupVbs = Join-Path $StartupDir 'ch-relay.vbs'
$NewStartupVbs = Join-Path $StartupDir 'ch-local.vbs'
$RelayDataDir = Join-Path $env:USERPROFILE '.ch-relay'
$CodexDir = Join-Path $env:USERPROFILE '.codex'

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$LocalPkgRoot = Split-Path -Parent $ScriptDir
$TempStage = $null

try {
  $PkgRoot = $LocalPkgRoot
  $CoreCandidate = Join-Path $PkgRoot 'app\ch-core.exe'
  if (-not (Test-Path -LiteralPath $CoreCandidate)) {
    if (-not $ZipUrl -or $ZipUrl -match 'REPLACE_OWNER') {
      throw 'Khong tim thay goi offline (app\ch-core.exe) va chua cau hinh RELEASE_ZIP_URL hop le.'
    }
    $TempStage = Join-Path $env:TEMP ('ch-local-dl-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $ZipFile = Join-Path $TempStage 'ch-local-setup.zip'
    $UnpackDir = Join-Path $TempStage 'unpacked'
    New-Item -ItemType Directory -Force -Path $UnpackDir | Out-Null
    Write-Info "Dang tai goi cai dat tu $ZipUrl ..."
    Download-FileWithResume $ZipUrl $ZipFile
    Expand-Archive -LiteralPath $ZipFile -DestinationPath $UnpackDir -Force
    $foundCore = Get-ChildItem -Path $UnpackDir -Filter 'ch-core.exe' -Recurse | Select-Object -First 1
    if (-not $foundCore) { throw 'Khong tim thay app\ch-core.exe trong file zip.' }
    $PkgRoot = Split-Path -Parent (Split-Path -Parent $foundCore.FullName)
  }

  Write-Info "Cai dat ch-local v2.0.15 (Policy: https://rh.frogh.fun) -> $InstallDir"

  if (-not $NoStart) {
    Write-Info 'Dung cac tien trinh ch-local / ch-relay cu (neu co)...'
    Get-Process -Name 'ch-relay','agent','agent-local','ch-core' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Get-CimInstance Win32_Process -Filter "Name='node.exe'" -ErrorAction SilentlyContinue |
      Where-Object { $_.CommandLine -match '(supervisor|local_policy_server|ws_worker)\.mjs' } |
      ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 600
  }

  if (Test-Path -LiteralPath $OldStartupVbs) {
    New-Item -ItemType Directory -Force -Path $RelayDataDir | Out-Null
    Move-Item -LiteralPath $OldStartupVbs -Destination (Join-Path $RelayDataDir 'ch-relay.vbs.disabled') -Force
    Write-Ok 'Da tat startup ch-relay.vbs cu (backup tai .ch-relay\ch-relay.vbs.disabled)'
  }

  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'scripts') | Out-Null

  Copy-Item -LiteralPath (Join-Path $PkgRoot 'app\agent-local.exe') -Destination (Join-Path $InstallDir 'agent-local.exe') -Force
  Copy-Item -LiteralPath (Join-Path $PkgRoot 'app\ch-core.exe') -Destination (Join-Path $InstallDir 'ch-core.exe') -Force
  $oldStartVbs = Join-Path $InstallDir 'start-hidden.vbs'
  if (Test-Path -LiteralPath $oldStartVbs) {
    Remove-Item -LiteralPath $oldStartVbs -Force -ErrorAction SilentlyContinue
  }

  foreach ($f in @('status.bat','restart.bat','stop.bat','uninstall.bat','README.txt')) {
    $src = Join-Path $PkgRoot $f
    if (Test-Path -LiteralPath $src) {
      Copy-Item -LiteralPath $src -Destination (Join-Path $InstallDir $f) -Force
    }
  }
  $uninstPs1 = Join-Path $PkgRoot 'scripts\uninstall.ps1'
  if (Test-Path -LiteralPath $uninstPs1) {
    Copy-Item -LiteralPath $uninstPs1 -Destination (Join-Path $InstallDir 'scripts\uninstall.ps1') -Force
  }
  Write-Ok "Da copy file chuong trinh vao $InstallDir"

  if (Test-Path -LiteralPath $NewStartupVbs) {
    Remove-Item -LiteralPath $NewStartupVbs -Force -ErrorAction SilentlyContinue
    Write-Ok "Da go Startup VBS cu: $NewStartupVbs"
  }

  $CoreExe = Join-Path $InstallDir 'ch-core.exe'
  $RunRegPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
  if (-not (Test-Path -LiteralPath $RunRegPath)) {
    New-Item -Path $RunRegPath -Force | Out-Null
  }
  $EscCoreExe = $CoreExe.Replace("'", "''")
  $EscInstallDir = $InstallDir.Replace("'", "''")
  $RunCmd = "powershell.exe -NoProfile -WindowStyle Hidden -Command `"Start-Process '$EscCoreExe' -ArgumentList '--supervisor' -WorkingDirectory '$EscInstallDir' -WindowStyle Hidden`""
  Set-ItemProperty -LiteralPath $RunRegPath -Name 'RHProxy' -Value $RunCmd -Type String
  Write-Ok 'Da dang ky khoi dong cung Windows (HKCU Run\RHProxy).'

  if (-not $NoStart) {
    Write-Info 'Dang khoi dong stack ngam...'
    Start-Process -FilePath $CoreExe -ArgumentList '--supervisor' -WorkingDirectory $InstallDir -WindowStyle Hidden
    $deadline = (Get-Date).AddSeconds(20)
    $ready = $false
    while ((Get-Date) -lt $deadline) {
      try {
        & (Join-Path $InstallDir 'ch-core.exe') --status *> $null
        if ($LASTEXITCODE -eq 0) { $ready = $true; break }
      } catch {}
      Start-Sleep -Milliseconds 600
    }
    if (-not $ready) {
      Write-Warn 'Stack dang khoi dong cham hon du kien (chua du ca 3 cong). Kiem tra bang status.bat.'
    } else {
      Write-Ok 'Tat ca cac cong 11500 / 11504 / 11510 da san sang!'
    }

    # Auto-activate 12h trial once per machine only if no license key is installed yet
    try {
      $st = Invoke-RestMethod -Uri 'http://127.0.0.1:11504/api/status' -Method Get -TimeoutSec 5 -ErrorAction Stop
      if ($null -ne $st -and $st.hasKey -eq $false) {
        $machineGuid = ''
        try {
          $mg = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name 'MachineGuid' -ErrorAction Stop).MachineGuid
          if ($null -ne $mg) { $machineGuid = ([string]$mg).Trim() }
        } catch {}

        $boardUuid = ''
        try {
          $bu = (Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction Stop | Select-Object -First 1 -ExpandProperty UUID)
          if ($null -ne $bu) { $boardUuid = ([string]$bu).Trim() }
        } catch {}

        $rawId = if ($machineGuid -or $boardUuid) { "$machineGuid|$boardUuid" } else { "$env:COMPUTERNAME|$env:USERDOMAIN|$env:PROCESSOR_IDENTIFIER" }
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
          $hashBytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($rawId))
        } finally {
          $sha.Dispose()
        }
        $deviceHash = ([System.BitConverter]::ToString($hashBytes)).Replace('-', '').ToLowerInvariant()

        $trialBase = 'https://rh.frogh.fun'
        if (-not $trialBase -or $trialBase.StartsWith('{{')) { $trialBase = 'https://rh.frogh.fun' }
        $trialUrl = $trialBase.TrimEnd('/') + '/v1/trial'

        $trialBody = (@{ deviceHash = $deviceHash } | ConvertTo-Json -Compress)
        $trialResp = Invoke-RestMethod -Uri $trialUrl -Method Post -ContentType 'application/json' -Body $trialBody -TimeoutSec 8 -ErrorAction Stop
        if ($null -ne $trialResp -and $trialResp.ok -eq $true -and $trialResp.key) {
          $actHeaders = @{ 'x-ch-relay' = '1'; 'Origin' = 'http://127.0.0.1:11504' }
          $actBody = (@{ key = [string]$trialResp.key } | ConvertTo-Json -Compress)
          Invoke-RestMethod -Uri 'http://127.0.0.1:11504/api/license' -Method Post -Headers $actHeaders -ContentType 'application/json' -Body $actBody -TimeoutSec 10 -ErrorAction Stop | Out-Null
          Write-Ok 'Da tu dong kich hoat dung thu 12 gio!'
        }
      }
    } catch {}
  }

  # Backup & configure Codex
  New-Item -ItemType Directory -Force -Path $CodexDir | Out-Null
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $cfgPath = Join-Path $CodexDir 'config.toml'
  $agentsPath = Join-Path $CodexDir 'AGENTS.md'

  if (Test-Path -LiteralPath $cfgPath) {
    Copy-Item -LiteralPath $cfgPath -Destination "$cfgPath.bak-pre-chlocal-$stamp" -Force
  }
  if (Test-Path -LiteralPath $agentsPath) {
    Copy-Item -LiteralPath $agentsPath -Destination "$agentsPath.bak-pre-chlocal-$stamp" -Force
  }

  if (-not $SkipSync) {
    if (-not $NoBrowser) {
      $codexProcs = @(Get-Process -Name 'ChatGPT', 'Codex', 'codex' -ErrorAction SilentlyContinue)
      if ($codexProcs.Count -gt 0) {
        Write-Info 'Dang dong ChatGPT / Codex truoc khi dong bo config.toml (tranh ghi de cau hinh)...'
        $codexProcs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 600
      }
    }
    Write-Info 'Dang dong bo cau hinh Codex (agent-local.exe sync + ch-core.exe --sync-catalog)...'
    & (Join-Path $InstallDir 'agent-local.exe') sync
    if ($LASTEXITCODE -ne 0) {
      Write-Warn "agent-local.exe sync tra ma loi $LASTEXITCODE (co the port 11500 chua san sang)."
    }
    & (Join-Path $InstallDir 'ch-core.exe') --sync-catalog
    if ($LASTEXITCODE -eq 0) {
      Write-Ok 'Da dong bo config.toml & rh-catalog.json (mo khoa GPT-6.3-Astra + full reasoning).'
    } else {
      Write-Warn "ch-core.exe --sync-catalog tra ma loi $LASTEXITCODE."
    }
  }

  # Idempotently apply ambient-suggestions-enabled = false & enabled-reasoning-efforts
  $cfgText = if (Test-Path -LiteralPath $cfgPath) { [System.IO.File]::ReadAllText($cfgPath, [System.Text.Encoding]::UTF8) } else { "" }
  $lines = @()
  if ($cfgText.Length -gt 0) {
    $lines = $cfgText -split "`r?`n"
  }

  $firstSectionIdx = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*\[') { $firstSectionIdx = $i; break }
  }

  $topLines = if ($firstSectionIdx -ge 0) { @($lines[0..($firstSectionIdx - 1)]) } else { @($lines) }
  $restLines = if ($firstSectionIdx -ge 0) { @($lines[$firstSectionIdx..($lines.Count - 1)]) } else { @() }

  $filteredTop = New-Object System.Collections.Generic.List[string]
  $hasAmbient = $false
  $hasEfforts = $false
  foreach ($ln in $topLines) {
    if ($ln -match '^\s*ambient-suggestions-enabled\s*=') {
      if (-not $hasAmbient) {
        $filteredTop.Add('ambient-suggestions-enabled = false')
        $hasAmbient = $true
      }
      continue
    }
    if ($ln -match '^\s*enabled-reasoning-efforts\s*=') {
      if (-not $hasEfforts) {
        $filteredTop.Add('enabled-reasoning-efforts = ["low", "medium", "high", "xhigh", "max", "ultra", "persistent"]')
        $hasEfforts = $true
      }
      continue
    }
    $filteredTop.Add($ln)
  }
  if (-not $hasEfforts) {
    $filteredTop.Add('enabled-reasoning-efforts = ["low", "medium", "high", "xhigh", "max", "ultra", "persistent"]')
  }
  if (-not $hasAmbient) {
    $filteredTop.Add('ambient-suggestions-enabled = false')
  }

  $mergedLines = New-Object System.Collections.Generic.List[string]
  foreach ($ln in $filteredTop) { $mergedLines.Add($ln) }
  foreach ($ln in $restLines) { $mergedLines.Add($ln) }
  $newCfg = (($mergedLines.ToArray() -join "`r`n").TrimEnd()) + "`r`n"
  [System.IO.File]::WriteAllText($cfgPath, $newCfg, (New-Object System.Text.UTF8Encoding($false)))
  Write-Ok 'Da ap toi uu config.toml (enabled-reasoning-efforts + ambient-suggestions-enabled = false)'

  # Idempotently insert/update tiering block in AGENTS.md
  $tierBlock = @'
<!-- BEGIN ch-local-tiering -->
## Model Tiering Strategy (Sub-Agent Delegation)
- Primary root model: keep the user's selected model (`gpt-6.3-astra`, `gpt-6.2-astra`, or `gpt-6-astra`) for top-level orchestration, deep code edits, complex debugging, and multi-step planning.
- Sub-agent delegation: whenever spawning sub-agents (`spawn_agent`), prefer `gpt-6-astra` or the active `gpt-6.*-astra` model (`reasoning_effort = "low"` or `"medium"` for search, log inspection, docs reading, mechanical boilerplate, or isolated verification; `"high"`, `"xhigh"`, or `"max"` for complex architecture, deep debugging, or final security/edge-case review).
- Avoid inheriting the root thread's full history into sub-agents unless required; pass `fork_turns = "none"` with a concise self-contained prompt.
<!-- END ch-local-tiering -->
'@.Trim()

  $agentsText = if (Test-Path -LiteralPath $agentsPath) { [System.IO.File]::ReadAllText($agentsPath, [System.Text.Encoding]::UTF8) } else { "" }
  $pattern = '(?s)<!-- BEGIN ch-local-tiering -->.*?<!-- END ch-local-tiering -->'
  if ($agentsText -match $pattern) {
    $newAgents = [System.Text.RegularExpressions.Regex]::Replace($agentsText, $pattern, $tierBlock)
  } elseif ([string]::IsNullOrWhiteSpace($agentsText)) {
    $newAgents = $tierBlock + "`r`n"
  } else {
    $newAgents = $agentsText.TrimEnd() + "`r`n`r`n" + $tierBlock + "`r`n"
  }
  [System.IO.File]::WriteAllText($agentsPath, $newAgents, (New-Object System.Text.UTF8Encoding($false)))
  Write-Ok 'Da cap nhat AGENTS.md (co the marker ch-local-tiering de go sach khi uninstall).'

  if (-not $NoStart) {
    Write-Host ''
    & (Join-Path $InstallDir 'ch-core.exe') --status
  }

  if (-not $NoBrowser -and -not $NoStart) {
    Write-Info 'Dang mo Admin UI http://127.0.0.1:11504 de nhap License Key & dang nhap ChatGPT...'
    Start-Process 'http://127.0.0.1:11504'
  }

  Write-Host ''
  Write-Ok 'CAI DAT HOAN TAT!'
  Write-Host "    Thu muc cai dat : $InstallDir"
  Write-Host '    Admin UI        : http://127.0.0.1:11504 (nhap license key + OAuth)'
  Write-Host '    Kiem tra nhanh  : chay status.bat trong thu muc cai dat'
} finally {
  if ($TempStage -and (Test-Path -LiteralPath $TempStage)) {
    Remove-Item -LiteralPath $TempStage -Recurse -Force -ErrorAction SilentlyContinue
  }
}
