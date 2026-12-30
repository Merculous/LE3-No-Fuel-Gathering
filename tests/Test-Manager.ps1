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
if (!$Archive) { $Archive = & "$PSScriptRoot/../tools/Build.ps1" }
$release = Read-Release $Archive
$root = Join-Path $PSScriptRoot "../.work/manager-$([guid]::NewGuid().ToString('N'))"
$Manager = (Resolve-Path $Manager).Path
foreach ($mode in $release.Modes.Keys) {
    $work = Join-Path $root $mode
    $dir = [IO.Directory]::CreateDirectory((Join-Path $work 'MergeMods')).FullName
    [IO.File]::WriteAllText((Join-Path $work 'moddesc.ini'), $release.Descriptor)
    $manifest = $release.Modes[$mode]
    $scripts = @{}
    foreach ($change in $manifest.files[0].changes) {
        $name = $change.scriptupdate.scriptfilename
        if ($name -cnotin 'Initialize.uc','ObjectVisited.uc') { throw "Unexpected script $name" }
        $scripts[$change.entryname] = $change.scriptupdate.scripttext
        [IO.File]::WriteAllText((Join-Path $dir $name), $change.scriptupdate.scripttext)
        $change.scriptupdate.PSObject.Properties.Remove('scripttext')
    }
    $inputPath = Join-Path $dir "$mode.json"
    $resultPath = Join-Path $dir "$mode.m3m"
    [IO.File]::WriteAllText($inputPath, ($manifest | ConvertTo-Json -Depth 10))
    Start-Process -FilePath $Manager -WindowStyle Hidden -ArgumentList @(
        '--compilemergemod', ('"' + $inputPath + '"'), '--featurelevel', '8.1'
    )
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!(Test-Path $resultPath) -and $timer.Elapsed.TotalSeconds -lt 75) {
        Start-Sleep -Milliseconds 500
    }
    if (!(Test-Path $resultPath)) { throw "M3 did not return $resultPath. Check the Mod Manager window and log." }
    $parsed = Read-Merge ([IO.File]::ReadAllBytes($resultPath))
    if ($parsed.game -ne 'LE3' -or $parsed.files.Count -ne 1 -or
        $parsed.files[0].filename -ne 'SFXGame.pcc' -or $parsed.files[0].changes.Count -ne 2) {
        throw "M3 returned unexpected targets for $mode"
    }
    foreach ($change in $parsed.files[0].changes) {
        if ($change.scriptupdate.scripttext -cne $scripts[$change.entryname]) {
            throw "M3 returned different script text for $mode"
        }
    }
    Write-Host "PASS $mode - M3 compiler agreed on both scripts and targets"
}
