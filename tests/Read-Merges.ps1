#requires -Version 7.6
# Use M3 itself to validate and decompress v2, in a separate editor process.
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/../tools/M3.ps1"
. "$PSScriptRoot/Read-Release.ps1"
Import-ModManager
$files = Read-ModFiles $Path
$modes = [ordered]@{}
foreach ($name in $files.Keys) {
    if ($name -cnotmatch '^MergeMods/([A-Za-z]+)\.m3m$') { continue }
    $id = $Matches[1]
    $stream = [IO.MemoryStream]::new($files[$name], $false)
    try {
        $merge = [ME3TweaksModManager.modmanager.objects.mod.merge.MergeModLoader]::LoadMergeMod($stream, "$id.m3m", $true, $true)
        if ($merge.MergeModVersion -ne 2 -or $stream.Position -ne $stream.Length) { throw "Invalid M3M file $id" }
        $stream.Position = 5
        $manifest = [ME3TweaksModManager.modmanager.objects.mod.merge.v1.MergeMod1]::ReadMergeModString($stream, 2) | ConvertFrom-Json
        $needed = @('Initialize.uc','ObjectVisited.uc')
        if ($id -ne 'Restore') { $needed += 'NFG_FuelMode.uc','NFG_FuelHints.uc' }
        if (Compare-Object $needed @($merge.Assets.Keys) -CaseSensitive) { throw "Unexpected embedded files for $id" }
        foreach ($change in $manifest.files[0].changes) {
            if ($change.classupdate -and !$change.scriptupdate) {
                $file = $change.classupdate.assetname
                $change.classupdate | Add-Member -NotePropertyName scripttext -NotePropertyValue ($merge.Assets[$file].AsString())
            } elseif ($change.scriptupdate -and !$change.classupdate) {
                $file = $change.scriptupdate.scriptfilename
                $change.scriptupdate.scripttext = $merge.Assets[$file].AsString()
            } else { throw "Unexpected change in $id" }
        }
        $modes[$id] = $manifest
    } finally { $stream.Dispose() }
}
ConvertTo-Json -InputObject $modes -Depth 15 -Compress
