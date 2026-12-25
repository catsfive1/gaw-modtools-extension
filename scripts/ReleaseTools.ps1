# Shared by the build, local deployment and distribution entry points.
# The release commands must fail before any output is changed if GitHub is unavailable.
function Get-GawPublishedRelease {
    & node (Join-Path $PSScriptRoot 'release.mjs') verify --published | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'GitHub master and local release verification failed.' }
    Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '../release/current.json') | ConvertFrom-Json
}

function Test-GawArchive($Path, $Release) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $names = @($Release.files.PSObject.Properties.Name)
        if ($zip.Entries.Count -ne $names.Count) { throw 'Unexpected ZIP inventory' }
        foreach ($name in $names) {
            $entry = $zip.GetEntry($name)
            if (!$entry) { throw "Missing ZIP entry $name" }
            $stream = $entry.Open()
            try { $digest = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
            finally { $stream.Dispose() }
            if ($digest -ne $Release.files.$name) { throw "Wrong ZIP contents for $name" }
        }
    } finally {
        $sha.Dispose()
        $zip.Dispose()
    }
}

function New-GawArchive($Root, $Path, $Release) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $temporary = "$Path.$([guid]::NewGuid()).tmp"
    $zip = [System.IO.Compression.ZipFile]::Open($temporary, 'Create')
    try {
        foreach ($name in $Release.files.PSObject.Properties.Name) {
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $Root $name), $name)
        }
    } finally { $zip.Dispose() }
    Test-GawArchive $temporary $Release
    Move-Item -LiteralPath $temporary -Destination $Path -Force -ErrorAction Stop
    Test-GawArchive $Path $Release
}
