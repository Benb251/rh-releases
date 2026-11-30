param(
  [switch]$NoKill,
  [switch]$SkipUnsync
)

$ErrorActionPreference = 'Stop'

function Write-Info($msg) { Write-Host "[*] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[+] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[!] $msg" -ForegroundColor Yellow }

$InstallDir = Join-Path $env:LOCALAPPDATA 'ch-local'
$StartupVbs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\ch-local.vbs'
$CodexDir = Join-Path $env:USERPROFILE '.codex'
$ConfigPath = Join-Path $CodexDir 'config.toml'
$AgentsPath = Join-Path $CodexDir 'AGENTS.md'

$agentExe = Join-Path $InstallDir 'agent-local.exe'
if (-not $SkipUnsync -and (Test-Path -LiteralPath $agentExe)) {
  Write-Info 'Dang go cau hinh ch-local khoi Codex (agent-local.exe unsync)...'
  try {
    & $agentExe unsync | Out-Null
    Write-Ok 'Da unsync Codex.'
  } catch {
    Write-Warn "agent-local.exe unsync bao loi: $($_.Exception.Message)"
  }
}

if (-not $NoKill) {
  Write-Info 'Dang tat toan bo tien trinh ch-local...'
  Get-Process -Name 'agent-local','agent','ch-core' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Get-CimInstance Win32_Process -Filter "Name='node.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match '(supervisor|local_policy_server|ws_worker)\.mjs' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 500
  Write-Ok 'Da dung tat ca tien trinh.'
}

if (Test-Path -LiteralPath $StartupVbs) {
  Remove-Item -LiteralPath $StartupVbs -Force
  Write-Ok "Da go Startup: $StartupVbs"
}

$RunRegPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if (Test-Path -LiteralPath $RunRegPath) {
  $runProp = Get-ItemProperty -LiteralPath $RunRegPath -Name 'RHProxy' -ErrorAction SilentlyContinue
  if ($null -ne $runProp) {
    Remove-ItemProperty -LiteralPath $RunRegPath -Name 'RHProxy' -Force -ErrorAction SilentlyContinue
    Write-Ok 'Da go Registry Run: RHProxy'
  }
}

if (Test-Path -LiteralPath $ConfigPath) {
  $rawCfg = [System.IO.File]::ReadAllText($ConfigPath, [System.Text.Encoding]::UTF8)
  $useCrlf = $rawCfg.Contains("`r`n")
  $lines = ($rawCfg -replace "`r`n", "`n") -split "`n"
  $kept = New-Object System.Collections.Generic.List[string]
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $ln = $lines[$i]
    if ($ln -match '^\s*#\s*Managed by\b') {
      while (($i + 1) -lt $lines.Count -and $lines[$i + 1] -match '^\s*#\s*Managed by\b') {
        $i++
      }
      if (($i + 1) -lt $lines.Count) { $i++ }
      continue
    }
    if ($ln -match '^\s*#CHR-OFF#\s?(.*)$') {
      $kept.Add($Matches[1])
      continue
    }
    $kept.Add($ln)
  }
  $outCfg = ($kept.ToArray() -join "`n").TrimEnd()
  if ($outCfg) { $outCfg += "`n" }
  if ($useCrlf) { $outCfg = $outCfg -replace "`n", "`r`n" }
  if ($outCfg -ne $rawCfg) {
    [System.IO.File]::WriteAllText($ConfigPath, $outCfg, (New-Object System.Text.UTF8Encoding($false)))
    Write-Ok 'Da go khoi quan ly khoi config.toml.'
  }
}

if (Test-Path -LiteralPath $AgentsPath) {
  $agentsText = [System.IO.File]::ReadAllText($AgentsPath, [System.Text.Encoding]::UTF8)
  $cleaned = $agentsText
  $cleaned = [System.Text.RegularExpressions.Regex]::Replace(
    $cleaned,
    '(?s)(\r?\n)*<!--\s*BEGIN ch-local-tiering\s*-->.*?<!--\s*END ch-local-tiering\s*-->(\r?\n)*',
    "`r`n"
  )
  $cleaned = [System.Text.RegularExpressions.Regex]::Replace(
    $cleaned,
    '(?s)(\r?\n)*<!--\s*BEGIN Managed by\b.*?<!--\s*END Managed by\b.*?-->(\r?\n)*',
    "`r`n"
  )
  $cleaned = $cleaned.Trim()
  if ($cleaned -ne $agentsText.Trim()) {
    if ([string]::IsNullOrWhiteSpace($cleaned)) {
      Remove-Item -LiteralPath $AgentsPath -Force
    } else {
      [System.IO.File]::WriteAllText($AgentsPath, $cleaned + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
    Write-Ok 'Da go khoi ch-local khoi AGENTS.md (giu nguyen noi dung rieng).'
  }
}

if (Test-Path -LiteralPath $InstallDir) {
  try {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction Stop
    Write-Ok "Da xoa thu muc cai dat: $InstallDir"
  } catch {
    Write-Warn 'Mot so file dang duoc khoa, xoa sach phan con lai...'
    Get-ChildItem -LiteralPath $InstallDir -Force -ErrorAction SilentlyContinue | ForEach-Object {
      Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
}

Write-Host ''
Write-Ok 'GO CAI DAT HOAN TAT!'
