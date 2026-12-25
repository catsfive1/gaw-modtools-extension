<#
  Deploy the published release to the existing GAW unpacked extension.
  Refuse an unknown install, local edits, or a different extension identity.
  Run with pwsh -File scripts/deploy-unpacked.ps1
#>
[CmdletBinding()]
param([switch]$NoPause)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$log = New-Object System.Collections.ArrayList
function Log($msg, $color='Gray'){
  $stamped = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
  Write-Host $stamped -ForegroundColor $color
  [void]$log.Add($stamped)
}

# --- Anti-fragile header (AGENTS.md S19a): plain-language purpose + pre-announce ---
Write-Host ''
Write-Host '=== DEPLOY GAW ModTools to local Chrome (load-unpacked) ===' -ForegroundColor White
Write-Host 'Copies the current source build into the folder Chrome loads from.' -ForegroundColor Gray
Write-Host 'No elevation needed. No data is deleted; files are overwritten in place.' -ForegroundColor Gray
Write-Host ''

$RepoRoot    = Split-Path -Parent $PSScriptRoot
$DeployDir = 'D:\AI\_PROJECTS\dist\browser-ext-live\bibeneljldgefmgggajdjlalienkoghj'

try {
  . (Join-Path $PSScriptRoot 'ReleaseTools.ps1')
  $release = Get-GawPublishedRelease
  $version = $release.version
  Log "Deploy target: $DeployDir"
  if ((Split-Path -Leaf $DeployDir) -cne $release.extensionId) { throw 'Unexpected extension target' }
  $files = @($release.files.PSObject.Properties.Name)
  & node (Join-Path $PSScriptRoot 'release.mjs') installed $DeployDir
  if ($LASTEXITCODE -ne 0) { throw 'Unrecognized install. Preserve it and investigate before deploying.' }

  # Back up the existing verified files outside the browser directory.
  $backup = Join-Path (Split-Path -Parent (Split-Path -Parent $DeployDir)) ("gaw-backup-" + [guid]::NewGuid())
  New-Item -ItemType Directory -Path (Join-Path $backup 'icons') -Force | Out-Null
  foreach ($name in $files) {
    Copy-Item -LiteralPath (Join-Path $DeployDir $name) -Destination (Join-Path $backup $name)
  }
  Log "Previous release saved to $backup"
  try {
    foreach ($name in $files) {
      Copy-Item -LiteralPath (Join-Path $RepoRoot $name) -Destination (Join-Path $DeployDir $name) -Force
    }
    & node (Join-Path $PSScriptRoot 'release.mjs') verify --dir $DeployDir
    if ($LASTEXITCODE -ne 0) { throw 'Verification of the deployed files failed' }
  } catch {
    foreach ($name in $files) {
      Copy-Item -LiteralPath (Join-Path $backup $name) -Destination (Join-Path $DeployDir $name) -Force
    }
    throw
  }

  # --- Final report buffer (AGENTS.md S0 step 1) ---
  $report = @(
    "DEPLOY REPORT - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
    "Source:  $RepoRoot (v$version)",
    "Target:  $DeployDir",
    "Files:   $($files.Count) verified files including icons",
    "Status:  SUCCESS - reload the extension in chrome://extensions to see changes",
    "NOTE:    This script only updates the load-unpacked folder. Web Store publish still needs build-zip.ps1."
  ) -join "`n"

  # --- Step 2: write full debug log to logs/ (NOT clipboard, per AGENTS.md S9) ---
  $logDir = 'D:\AI\_PROJECTS\logs'
  if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
  $logFile = Join-Path $logDir ("deploy-unpacked-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
  $report + "`n`n--- verbose log ---`n" + ($log -join "`n") | Out-File -FilePath $logFile -Encoding UTF8
  Log "Log written: $logFile" 'DarkGray'

  Write-Host ''
  Write-Host 'SUCCESS. Reload GAW ModTools in chrome://extensions to see the update.' -ForegroundColor Green

  # --- Step 3: E-C-G beep (AGENTS.md S0 step 3) ---
  try {
    [console]::beep(659,160); [console]::beep(523,160); [console]::beep(784,800)
  } catch {}

  # --- Step 4: pause unless -NoPause (AGENTS.md S0 step 4) ---
  if (-not $NoPause) { Read-Host "`nPress Enter to close" }

} catch {
  $err = "DEPLOY FAILED: $($_.Exception.Message)"
  Write-Host $err -ForegroundColor Red
  $logDir = 'D:\AI\_PROJECTS\logs'
  if (Test-Path $logDir) {
    $logFile = Join-Path $logDir ("deploy-unpacked-FAIL-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $err + "`n`n" + ($log -join "`n") | Out-File -FilePath $logFile -Encoding UTF8
    Write-Host "Failure log: $logFile" -ForegroundColor DarkGray
  }
  try { [console]::beep(200,600) } catch {}
  if (-not $NoPause) { Read-Host "`nPress Enter to close" }
  exit 1
}
