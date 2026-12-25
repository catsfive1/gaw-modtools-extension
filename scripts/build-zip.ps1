<#
.SYNOPSIS
  Stage and ZIP the extension for Chrome Web Store / direct distribution.
.DESCRIPTION
  Requires a clean, verified GitHub master checkout. Builds and verifies the
  distribution ZIP without changing any installed extension.
#>
[CmdletBinding()]
param([switch]$NoPause, [switch]$CopyLog)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$log = New-Object System.Collections.ArrayList
function Log($msg, $color='Gray'){
  $stamped = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
  Write-Host $stamped -ForegroundColor $color
  [void]$log.Add($stamped)
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$DistDir = 'D:\AI\_PROJECTS\dist'

try {
  Log "RepoRoot: $RepoRoot" 'Cyan'
  . (Join-Path $PSScriptRoot 'ReleaseTools.ps1')
  $release = Get-GawPublishedRelease
  $version = $release.version
  if (-not (Test-Path $DistDir)) { New-Item -ItemType Directory -Path $DistDir | Out-Null }
  $outZip = Join-Path $DistDir ("gaw-modtools-chrome-store-v$version.zip")
  New-GawArchive $RepoRoot $outZip $release
  Log 'Verified every ZIP entry. Use deploy-unpacked.ps1 to update the browser separately.' 'Green'

  $info = Get-Item $outZip
  $sha = (Get-FileHash $outZip -Algorithm SHA256).Hash.ToLower()
  $sizeKB = [math]::Round($info.Length / 1KB, 1)
  Log '' 'Gray'
  Log '=== BUILD SUMMARY ===' 'Green'
  Log "version: $version" 'Green'
  Log "path:    $outZip" 'Green'
  Log "size:    $sizeKB KB" 'Green'
  Log "sha256:  $sha" 'Green'

  # Persist the log for recovery
  $logRoot = 'D:\AI\_PROJECTS\logs'
  if (-not (Test-Path $logRoot)) { New-Item -ItemType Directory -Path $logRoot | Out-Null }
  $logPath = Join-Path $logRoot ("build-zip-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".log")
  $log | Set-Content -Path $logPath -Encoding UTF8

  # Clipboard only on explicit request (AGENTS.md section 9, revoked 2026-07-29:
  # the clipboard is Commander's; the full log is already on file above)
  if ($CopyLog) { ($log -join "`r`n") | Set-Clipboard; Log '[log copied to clipboard (opt-in)]' 'Green' }

  # E-C-G beep
  try {
    [Console]::Beep(659, 160); Start-Sleep -Milliseconds 100
    [Console]::Beep(523, 160); Start-Sleep -Milliseconds 100
    [Console]::Beep(784, 800)
  } catch {}

  if (-not $NoPause) { Read-Host 'Press Enter to exit' | Out-Null }
  exit 0
}
catch {
  Log ("FAIL: " + $_.Exception.Message) 'Red'
  Log ("  at: " + $_.InvocationInfo.PositionMessage) 'DarkGray'
  $logRoot = 'D:\AI\_PROJECTS\logs'
  if (Test-Path $logRoot) { ($log -join "`r`n") | Out-File (Join-Path $logRoot ('build-zip-FAIL-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')) -Encoding UTF8 }
  if ($CopyLog) { ($log -join "`r`n") | Set-Clipboard; Log '[log copied to clipboard (opt-in)]' 'Yellow' }
  try {
    [Console]::Beep(440, 160); Start-Sleep -Milliseconds 100
    [Console]::Beep(330, 600)
  } catch {}
  if (-not $NoPause) { Read-Host 'Press Enter to exit' | Out-Null }
  exit 2
}
