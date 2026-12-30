#requires -Version 5.1
# Run after testing a clean Git checkout. Archive only the same committed sources.
[CmdletBinding()]
param([string]$Directory = (Join-Path $PSScriptRoot '../dist'))
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$status = git -C $root status --porcelain
if ($LASTEXITCODE -or $status) { throw 'Commit or set aside local edits before packaging source.' }
$descriptor = Get-Content -Raw -LiteralPath "$root/src/moddesc.template.ini"
if ($descriptor -notmatch '(?m)^modver = (\d+\.\d+\.\d+)\r?$') { throw 'Missing mod version' }
$name = "No-Fuel-Gathering-Source-$($Matches[1])"
$dest = [IO.Directory]::CreateDirectory($Directory).FullName
$file = Join-Path $dest "$name.zip"
# Store the committed text verbatim. UTC keeps ZIP timestamps independent of the builder.
$oldZone = $env:TZ
try {
    $env:TZ = 'UTC0'
    git -C $root archive --format=zip -0 "--prefix=$name/" "--output=$file" HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Could not create Git archive' }
} finally { $env:TZ = $oldZone }
$hash = (Get-FileHash -LiteralPath $file).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$file.sha256", "$hash  $name.zip`n")
Write-Host "Built $name.zip ($hash)"
