#requires -Version 7.6
# Run the same manifest compiler as M3's --compilemergemod command without its UI.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/M3.ps1"
Import-ModManager
$choices = Get-Content "$PSScriptRoot/../src/options.json" -Raw | ConvertFrom-Json
foreach ($choice in $choices) {
    $id = $choice.id
    if ($id -cnotmatch '^[A-Za-z]+$') { throw 'Invalid merge name' }
    $manifest = Join-Path $Directory "$id/$id.json"
    $path = [ME3TweaksModManager.modmanager.objects.mod.merge.MergeModLoader]::SerializeManifest($manifest, 2)
    if (!(Test-Path -LiteralPath $path)) { throw "Missing compiled merge for $id" }
}
Write-Verbose "Compiled $($choices.Count) merge mods with ME3Tweaks Mod Manager."
