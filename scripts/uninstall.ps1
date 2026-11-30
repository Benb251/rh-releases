param(
  [switch]$NoKill,
  [switch]$SkipUnsync,
  [switch]$KeepData,
  [switch]$DeleteData
)

$ErrorActionPreference = 'Stop'

function Write-Info($msg) { Write-Host "[*] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[+] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[!] $msg" -ForegroundColor Yellow }

$InstallDir = Join-Path $env:LOCALAPPDATA 'ch-local'
$StartupVbs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup\ch-local.vbs'
$RelayDataDir = Join-Path $env:USERPROFILE '.ch-relay'
$CodexDir = Join-Path $env:USERPROFILE '.codex'
$AgentsPath = Join-Path $CodexDir 'AGENTS.md'

$agentExe = Join-Path $InstallDir 'agent-local.exe'
if (-not $SkipUnsync -and (Test-Path -LiteralPath $agentExe)) {
  Write-Info 'Dang go cau hinh ch-relay khoi Codex (agent-local.exe unsync)...'
  try {
    & $agentExe unsync | Out-Null
    Write-Ok 'Da unsync Codex.'
  } catch {
    Write-Warn "agent-local.exe unsync bao loi: $($_.Exception.Message)"
  }
}

if (-not $NoKill) {
  Write-Info 'Dang tat toan bo tien trinh ch-local...'
  Get-Process -Name 'agent-local','agent','ch-relay','ch-core' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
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

if (Test-Path -LiteralPath $AgentsPath) {
  $agentsText = [System.IO.File]::ReadAllText($AgentsPath, [System.Text.Encoding]::UTF8)
  $pattern = '(?s)(\r?\n)*<!-- BEGIN ch-local-tiering -->.*?<!-- END ch-local-tiering -->(\r?\n)*'
  if ($agentsText -match $pattern) {
    $cleaned = [System.Text.RegularExpressions.Regex]::Replace($agentsText, $pattern, "`r`n").Trim()
    if ([string]::IsNullOrWhiteSpace($cleaned)) {
      Remove-Item -LiteralPath $AgentsPath -Force
    } else {
      [System.IO.File]::WriteAllText($AgentsPath, $cleaned + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
    Write-Ok 'Da go khoi ch-local-tiering khoi AGENTS.md (giu nguyen noi dung rieng).'
  }
}

if (Test-Path -LiteralPath $InstallDir) {
  # If uninstall.ps1 was invoked from inside $InstallDir, remove contents cleanly via cmd delayed cleanup if locked
  try {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction Stop
    Write-Ok "Da xoa thu muc cai dat: $InstallDir"
  } catch {
    Write-Warn "Mot so file dang duoc khoa, xoa sach phan con lai..."
    Get-ChildItem -LiteralPath $InstallDir -Force -ErrorAction SilentlyContinue | ForEach-Object {
      Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
}

if ($DeleteData -and -not $KeepData -and (Test-Path -LiteralPath $RelayDataDir)) {
  Remove-Item -LiteralPath $RelayDataDir -Recurse -Force
  Write-Ok "Da xoa du lieu tai khoan & license: $RelayDataDir"
} elseif (Test-Path -LiteralPath $RelayDataDir) {
  Write-Info "Giu lai du lieu tai khoan & license tai: $RelayDataDir (chay lai uninstall.bat -DeleteData de xoa luon)."
}

Write-Host ''
Write-Ok 'GO CAI DAT HOAN TAT!'
