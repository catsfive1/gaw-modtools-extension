# Local and CI tests use a disposable folder. Never call the deployment or Drive commands.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'ReleaseTools.ps1')
$root = Split-Path -Parent $PSScriptRoot
$release = Get-Content -LiteralPath (Join-Path $root 'release/current.json') -Raw | ConvertFrom-Json
foreach ($script in 'build-zip.ps1','publish-to-drive.ps1','deploy-unpacked.ps1') {
    $errors = $null
    $path = Join-Path $PSScriptRoot $script
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$errors)
    if ($errors) { throw "$script parse failure $errors" }
    $guard = $ast.Find({param($n) $n -is [System.Management.Automation.Language.CommandAst] -and
                                  $n.GetCommandName() -eq 'Get-GawPublishedRelease'}, $true)
    if (!$guard) { throw "$script lacks the publication check" }
}
$dir = Join-Path ([IO.Path]::GetTempPath()) ("gaw-archive-" + [guid]::NewGuid())
$null = New-Item -ItemType Directory -Path $dir
$path = Join-Path $dir 'release.zip'
try {
    New-GawArchive $root $path $release
    $out = Join-Path $dir 'unpacked'
    [IO.Compression.ZipFile]::ExtractToDirectory($path, $out)
    & node (Join-Path $PSScriptRoot 'release.mjs') verify --dir $out
    if ($LASTEXITCODE -ne 0) { throw 'Invalid unpacked archive' }
    $zip = [IO.Compression.ZipFile]::Open($path, 'Update')
    try { $null = $zip.CreateEntry('unexpected.txt') } finally { $zip.Dispose() }
    try { Test-GawArchive $path $release; throw 'Contaminated ZIP accepted' }
    catch { if ($_.Exception.Message -ne 'Unexpected ZIP inventory') { throw } }
    Write-Host 'Verified ZIP round trip and rejection of an unexpected entry.'
} finally {
    if ((Resolve-Path -LiteralPath $dir).Path -eq $dir) {
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
}
