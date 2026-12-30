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
                $kind = 'Class'
                $update = $change.classupdate
                $file = $update.assetname
            } elseif ($change.scriptupdate -and !$change.classupdate) {
                $kind = 'Function'
                $update = $change.scriptupdate
                $file = $update.scriptfilename
            } else { throw "Unexpected change in $id" }

            # The standalone editor accepts some declarations M3 rejects during
            # installation. Parse the actual packaged text with M3's own library.
            $code = $merge.Assets[$file].AsString()
            $log = [LegendaryExplorerCore.UnrealScript.Compiling.Errors.MessageLog]::new()
            $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileOutlineAST($code, $kind, $log, 'LE3')
            if ($log.HasErrors -or !$result.Item1 -or $result.Item1.Name -cne $change.entryname.Split('.')[-1]) {
                throw "M3 parser rejected $id/$file. $($log.AllErrors -join ' ')"
            }
            if ($kind -eq 'Function') {
                if ($null -ne $update.scripttext) { throw "Unexpected inline script in $id/$file" }
                $update.scripttext = $code
            } else {
                $update | Add-Member -NotePropertyName scripttext -NotePropertyValue $code
            }
        }
        $modes[$id] = $manifest
    } finally { $stream.Dispose() }
}
ConvertTo-Json -InputObject $modes -Depth 15 -Compress
