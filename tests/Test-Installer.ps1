#requires -Version 7.6
# A fresh process keeps M3's own copy of LegendaryExplorerCore isolated.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/../tools/M3.ps1"
Import-ModManager

# Ask M3 to plan file destinations without invoking an installer or opening LE3.
function Test-FilePlan($mod, $target, $choice, $fov) {
    $id = $choice.OptionKey.Substring(3)
    if ($choice.Operation -ne 'OP_APPLY_MERGEMODS' -or $choice.MergeMods.Count -ne 1 -or
        $choice.MergeMods[0].MergeModFilename -cne "$id.m3m") { throw "Wrong merge for $id" }
    $plan = [ME3TweaksModManager.modmanager.objects.installer.ModInstallOptionsPackage]::new()
    $plan.InstallTarget = $target
    $plan.ModBeingInstalled = $mod
    foreach ($job in $mod.InstallationJobs) {
        $selected = $job.GetAllAlternates()
        [void]$selected.RemoveAll([Predicate[ME3TweaksModManager.modmanager.objects.alternates.AlternateOption]]{
            param($opt) !$opt.UIIsSelected
        })
        $plan.SelectedOptions[$job.Header] = $selected
    }
    $queue = $mod.GetInstallationQueues($plan)
    $flags = [Reflection.BindingFlags]'Instance,Public,NonPublic'
    $jobs = $queue.GetType().GetProperty('UnpackedJobMappings', $flags).GetValue($queue)
    $dlc = @($jobs.Keys | Where-Object Header -EQ 'CUSTOMDLC')
    if ($dlc.Count -ne 1) { throw "Missing or duplicate DLC job for $id" }
    $mapping = $jobs[$dlc[0]]
    $files = $mapping.GetType().GetProperty('FileMapping', $flags).GetValue($mapping)
    $cooked = 'DLC_MOD_NoFuelGathering\CookedPCConsole'
    $config = 'Default_DLC_MOD_NoFuelGathering.bin'
    $source = if ($id -eq 'Restore') { 'Restore' } elseif ($fov) { 'WithFov' } else { $cooked }
    if ($files.Count -ne 10 -or $files["$cooked\$config"].FilePath -cne "$source\$config") {
        throw "M3 planned the wrong configuration for $id"
    }
}

function Test-Choices($mod) {
    if (!$mod.ValidMod) { throw "Mod Manager rejected the mod. $($mod.LoadFailedReason)" }
    if ($mod.Game -ne 'LE3' -or $mod.ModName -cne 'No Fuel Gathering') { throw 'Wrong mod' }
    if ($mod.ModWebsite -cne 'https://www.nexusmods.com/masseffectlegendaryedition/mods/3720') { throw 'Incorrect Nexus Mods link' }
    $target = [ME3TweaksCoreWPF.Targets.GameTargetWPF]::new($mod.Game, "$PSScriptRoot\..\.work\plan", $false, $false, $true, $true)
    $options = $mod.GetAllAlternates()
    $visible = @($options | Where-Object { !$_.IsHidden })
    if (($visible.OptionKey -join ',') -cne 'NFGGalaxy,NFGTravel,NFGSystem,NFGReveal,NFGManual,NFGRestore') {
        throw 'Unexpected installer choices or order'
    }
    $installed = [LegendaryExplorerCore.Misc.CaseInsensitiveDictionary[ME3TweaksCore.GameFilesystem.MetaCMM]]::new()
    $update = $options[0].GetType().BaseType.GetMethod('UpdateSelectability', [Reflection.BindingFlags]'Instance,NonPublic')
    foreach ($variant in 0..3) {
        $installed.Clear()
        $patch = ($variant -band 1) -ne 0
        $fov = ($variant -band 2) -ne 0
        if ($patch) { $installed.Add('DLC_MOD_LE3Patch', [ME3TweaksCore.GameFilesystem.MetaCMM]::new()) }
        if ($fov) { $installed.Add('DLC_MOD_PersistentSettings', [ME3TweaksCore.GameFilesystem.MetaCMM]::new()) }
        foreach ($opt in $options) { $opt.SetupInitialSelection($null, $mod, $installed) }
        foreach ($opt in $options) { [void]$update.Invoke($opt, @($options, $mod, $null)) }
        $selected = @($visible | Where-Object UIIsSelected)
        if ($selected.Count -ne 1 -or $selected[0].OptionKey -ne 'NFGGalaxy') { throw 'Unexpected M3 default' }
        foreach ($choice in $visible) {
            $key = $choice.OptionKey
            $allowed = $patch -or $key -notin 'NFGManual','NFGReveal'
            if ($choice.UIIsSelectable -ne $allowed) { throw "M3 availability for $key with patch=$patch" }
            if (!$allowed) { continue }
            foreach ($opt in $visible) { $opt.UIIsSelected = $opt.OptionKey -eq $key }
            foreach ($opt in $options) { [void]$update.Invoke($opt, @($options, $mod, $null)) }
            foreach ($menu in $options | Where-Object OptionKey -Like 'NFGMenu*') {
                if ($menu.UIIsSelected -ne ($menu.OptionKey -eq $key.Replace('NFG','NFGMenu'))) {
                    throw "M3 selected an incorrect menu for $key"
                }
            }
            Test-FilePlan $mod $target $choice $fov
        }
    }
    Write-Host 'PASS Mod Manager parsed the installer, default, Community Patch dependencies and hidden menu choices'
}

$path = (Resolve-Path -LiteralPath $Path).Path
if (Test-Path -LiteralPath $path -PathType Container) {
    $mod = [ME3TweaksModManager.modmanager.objects.mod.Mod]::new((Join-Path $path 'moddesc.ini'), [LegendaryExplorerCore.Packages.MEGame]::LE3, $false)
    Test-Choices $mod
    $refs = $mod.GetAllRelativeReferences($true)
    $files = Get-ChildItem -LiteralPath $path -Recurse -Force -File | ForEach-Object { [IO.Path]::GetRelativePath($path, $_.FullName) }
    if (Compare-Object $refs $files -CaseSensitive) { throw 'M3 deployment file list differs from staging' }
} else {
    $archive = [SevenZip.SevenZipExtractor]::new($path)
    try {
        $ini = @($archive.ArchiveFileData | Where-Object FileName -CEQ 'moddesc.ini')
        if ($ini.Count -ne 1) { throw 'Expected a single root moddesc.ini' }
        $mod = [ME3TweaksModManager.modmanager.objects.mod.Mod]::new($ini[0], $archive)
        if (!$mod.CheckDeployedWithM3 -or !$mod.DeployedWithM3) { throw 'M3 did not recognize its deployment' }
        Test-Choices $mod
        Write-Host 'PASS Mod Manager import reports ValidMod=True and DeployedWithM3=True'
    } finally { $archive.Dispose() }
}
