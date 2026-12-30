#requires -Version 7.6
# Optional check using M3's own compiler. M3 is a desktop application and may stay open.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Manager,
    [string]$Archive
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/Read-Release.ps1"
$stage = & "$PSScriptRoot/../tools/Build.ps1"
if (!$Archive) { $Archive = $stage }
$release = Read-Release $Archive
$root = Join-Path $PSScriptRoot "../.work/manager-$([guid]::NewGuid().ToString('N'))"
$Manager = (Resolve-Path $Manager).Path
foreach ($mode in $release.Modes.Keys) {
    $work = Join-Path $root $mode
    $dir = [IO.Directory]::CreateDirectory((Join-Path $work 'MergeMods')).FullName
    [IO.File]::WriteAllText((Join-Path $work 'moddesc.ini'), $release.Descriptor)
    $source = Join-Path $PSScriptRoot "../.work/compiler/$mode"
    foreach ($file in Get-ChildItem -LiteralPath $source -File | Where-Object Extension -eq '.uc') {
        Copy-Item -LiteralPath $file.FullName -Destination $dir
    }
    $inputPath = Join-Path $dir "$mode.json"
    $resultPath = Join-Path $dir "$mode.m3m"
    Copy-Item -LiteralPath (Join-Path $source "$mode.json") -Destination $inputPath
    Start-Process -FilePath $Manager -WindowStyle Hidden -ArgumentList @(
        '--compilemergemod', ('"' + $inputPath + '"'), '--featurelevel', '9.0'
    )
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!(Test-Path $resultPath) -and $timer.Elapsed.TotalSeconds -lt 75) {
        Start-Sleep -Milliseconds 500
    }
    if (!(Test-Path $resultPath)) { throw "M3 did not return $resultPath. Check the Mod Manager window and log." }
    $compiled = [IO.File]::ReadAllBytes($resultPath)
    if (![Linq.Enumerable]::SequenceEqual[byte]($compiled, $release.Files["MergeMods/$mode.m3m"])) {
        throw "Desktop compiler disagrees with the packaged merge for $mode"
    }
    Write-Host "PASS $mode - M3 desktop compiler reproduced the complete merge"
}
