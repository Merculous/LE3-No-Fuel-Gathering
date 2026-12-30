# Invoked by Test-Game.ps1 after loading Legendary Explorer.
param([string]$Game, [switch]$Inventory)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$cooked = Join-Path $Game 'BioGame/CookedPCConsole'
$dlc = Join-Path $Game 'BioGame/DLC'
$filename = 'BioD_Nor_203aGalaxyMap.pcc'
$files = [LegendaryExplorerCore.GameFilesystem.MELoadedFiles]::GetFilesLoadedInGame('LE3', $true, $false, $false, $Game)
$active = $files[$filename]
$paths = @((Join-Path $cooked $filename)) + @(Get-ChildItem "$dlc/DLC_*/CookedPCConsole/$filename" | ForEach-Object FullName)
$types = @('SFXGalaxyMapDestroyedFuelDepot', 'SFXGalaxyMapFuelDepotDestroyable')
$labels = @{}
$menuName = 'DLC_MOD_NoFuelGathering'
$plotId = 54875
if ([LegendaryExplorerCore.PlotDatabase.PlotDatabases]::FindPlotBoolByID($plotId, 'LE3')) {
    throw "Plot bool $plotId is already in the plot database"
}
if ([LegendaryExplorerCore.PlotDatabase.PlotDatabases]::FindPlotIntByID(54874, 'LE3')) {
    throw 'Plot int 54874 is already in the plot database'
}
foreach ($mountFile in Get-ChildItem "$dlc/DLC_*/CookedPCConsole/Mount.dlc") {
    if ($mountFile.Directory.Parent.Name -eq $menuName) { continue }
    $mount = [LegendaryExplorerCore.GameFilesystem.MountFile]::new($mountFile.FullName)
    if ($mount.MountPriority -eq 19374) { throw "Mount priority conflict with $mountFile" }
    if ($mountFile.Directory.Parent.Name -eq 'DLC_MOD_PersistentSettings' -and $mount.MountPriority -ge 19374) {
        throw 'The FOV page must load before the extended settings page'
    }
}
foreach ($file in Get-ChildItem "$dlc/DLC_MOD_*/CookedPCConsole/Default_DLC*.bin") {
    if ($file.Directory.Parent.Name -eq $menuName) { continue }
    $stream = $file.OpenRead()
    try { $config = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::DecompileGame3ToMemory($stream) }
    finally { $stream.Dispose() }
    if ($config['BioUI.xml'] -match '(?<!\d)5487[45](?!\d)') { throw "Menu plot ID conflict with $file" }
    if ($config['BioUI.xml'] -match '\bOPTION_CONTENT_[23]\b') { throw "Option slot conflict with $file" }
    if ($file.Directory.Parent.Name -eq 'DLC_MOD_PersistentSettings') {
        $installed = [xml]$config['BioUI.xml']
        $page = $installed.SelectSingleNode('//Section[@name="sfxgame.biosfhandler_options"]/Property[@name="optionpages"]')
        $inputs = [IO.MemoryStream]::new($release.Dlc["WithFov/Default_$menuName.bin"])
        $menu = [xml][LegendaryExplorerCore.Coalesced.CoalescedConverter]::DecompileGame3ToMemory($inputs)['BioUI.xml']
        $remove = $menu.SelectSingleNode('//Property[@name="optionpages"]/Value[@type="4"]')
        if (!$page -or !$remove -or $page.InnerText -cne $remove.InnerText) { throw 'Installed FOV settings page differs from the extension target' }
        Write-Host 'PASS replacement targets the installed Mod controlled game settings page and preserves its FOV slot'
    }
}
function Get-LinkedEntries($entry, $name) {
    $links = $entry.GetProperties() | Where-Object { $_.Name.Name -eq $name }
    foreach ($link in $links) {
        if ($link.Value -gt 0) { $entry.FileRef.GetUExport($link.Value) }
    }
}

function Get-Scalar($entry, $name) {
    foreach ($property in $entry.GetProperties()) {
        if ($property.Name.Name -eq $name) { return $property.Value }
    }
}

$rows = foreach ($path in $paths) {
    $folder = (Get-Item -LiteralPath $path).Directory.Parent.Name
    $map = [LegendaryExplorerCore.Packages.MEPackageHandler]::OpenMEPackage($path)
    try {
        $root = @($map.Exports.Where({ $_.ClassName -eq 'SFXGalaxy' -and !$_.IsDefaultObject }))
        if ($root.Count -ne 1) { throw "Expected one galaxy in $folder" }
        $exports = $map.Exports.Where({ $_.ClassName -in $types -and !$_.IsDefaultObject })
        $seen = [Collections.Generic.HashSet[int]]::new()
        foreach ($region in (Get-LinkedEntries $root[0] 'Clusters')) {
            foreach ($system in (Get-LinkedEntries $region 'Systems')) {
                $children = @(Get-LinkedEntries $system 'Children')
                $relay = $children.Where({ $_.ClassName -eq 'SFXGalaxyMapMassRelay' }).Count -gt 0
                foreach ($site in (Get-LinkedEntries $system 'Planets')) {
                    if ($site.ClassName -notin $types) { continue }
                    if (!$seen.Add($site.UIndex) -or $site.idxLink -ne $system.UIndex -or
                        !$children.Where({ $_.UIndex -eq $site.UIndex }).Count) {
                        throw "Invalid or duplicate link for $($site.InstancedFullPath)"
                    }
                    if ($Inventory) {
                        [pscustomobject]@{
                            Package = $folder
                            Active = $path -eq $active
                            Cluster = Get-Scalar $region 'DisplayName'
                            System = Get-Scalar $system 'DisplayName'
                            Relay = $relay
                            X = Get-Scalar $site 'PosX'
                            Y = Get-Scalar $site 'PosY'
                            Class = $site.ClassName
                            Export = $site.UIndex
                        }
                    }
                }
            }
        }
        if ($folder -eq 'BioGame' -and $seen.Count -ne 62) { throw 'Base map differs from the expected 62 wrecks' }
        if ($folder -eq 'DLC_METR_Patch01' -and $seen.Count -ne 69) { throw 'Official patch map differs from 69 wrecks' }
        if ($path -eq $active -and !$seen.Count) { throw 'No supported depots found on the active map' }
        $marker = if ($path -eq $active) { ' (active)' } else { '' }
        Write-Host "$folder$marker - $($seen.Count) reachable of $($exports.Count) depot objects"
    } finally {
        $map.Dispose()
    }
}

if ($Inventory) {
    foreach ($row in $rows) {
        foreach ($key in $row.Cluster, $row.System) {
            if ($key) { $labels[$key] = $null }
        }
    }
}
foreach ($file in Get-ChildItem "$cooked/BIOGame_INT.tlk", "$dlc/DLC_*/CookedPCConsole/*_INT.tlk") {
    if ($file.Directory.Parent.Name -eq $menuName) { continue }
    $table = [LegendaryExplorerCore.TLK.ME2ME3.ME2ME3TalkFile]::new($file.FullName)
    foreach ($id in 73819370..73819405) {
        if ($null -ne $table.FindDataById($id, $false, $true, $true)) { throw "String ID $id conflict with $file" }
    }
    if ($Inventory) {
        # Only keep names needed for the local report, never extract whole TLKs.
        foreach ($key in @($labels.Keys)) {
            if (!$labels[$key]) { $labels[$key] = $table.FindDataById($key, $false, $true, $true) }
        }
    }
}
Write-Host 'No conflicts found in local mounts, BioUI menu data, English TLKs or the plot database.'

if ($Inventory) {
    foreach ($row in $rows) {
        if ($row.Cluster -and $labels[$row.Cluster]) { $row.Cluster = $labels[$row.Cluster] }
        if ($row.System -and $labels[$row.System]) { $row.System = $labels[$row.System] }
    }
    $dest = Join-Path $PSScriptRoot '../.work'
    [void][IO.Directory]::CreateDirectory($dest)
    $rows | Export-Csv -LiteralPath (Join-Path $dest 'depots.csv')
    Write-Host 'Wrote local inventory to .work/depots.csv'
}
