# Build the small configuration DLC in memory. No game packages are copied.
function Import-ExplorerCore {
    $library = Join-Path $PSScriptRoot '../.tools/lex/LegendaryExplorerCore.dll'
    if (!(Test-Path $library) -or
        (Get-FileHash $library).Hash -ne 'B8A90595E9C57F372A55B65E121AB7697416DFE496FB7B130FBD0E0F3D76715E') {
        throw 'Run tools/Setup.ps1 to install Legendary Explorer Core 6.6.0.6689'
    }
    [void][Reflection.Assembly]::LoadFrom((Resolve-Path $library).Path)
}

function Get-MenuAlternates {
    # A hidden DLC test controls both manual options. A single dependency per
    # alternate also avoids the old M3 behavior for multi-key conditions.
    $items = @('(Condition=COND_DLC_PRESENT,ConditionalDLC=DLC_MOD_LE3Patch,ModOperation=OP_NOTHING,OptionKey=NFGPatch,Hidden=True,FriendlyName="LE3 Community Patch",Description="Provides Mod Settings for fuel hints and mode changes.")')
    foreach ($mode in 'Manual','Reveal','Restore') {
        $dir = if ($mode -eq 'Restore') { 'Restore' } else { 'Hints' }
        $items += '(Condition=COND_MANUAL,ModOperation=OP_ADD_FOLDERFILES_TO_CUSTOMDLC,OptionKey=NFGMenu' + $mode +
            ',ModAltDLC=' + $dir + ',ModDestDLC=DLC_MOD_NoFuelGathering/CookedPCConsole,Hidden=True,' +
            'FriendlyName="Fuel settings for ' + $mode + '",Description="Use the matching menu configuration.",' +
            'DependsOnKeys="+NFG' + $mode + '",DependsOnMetAction=ACTION_DISALLOW_SELECT_CHECKED,DependsOnNotMetAction=ACTION_DISALLOW_SELECT)'
    }
    '(' + ($items -join ',') + ')'
}

function Add-MenuFiles($entries, $options) {
    $folder = 'DLC_MOD_NoFuelGathering'
    $cooked = "$folder/CookedPCConsole"
    $mount = [LegendaryExplorerCore.GameFilesystem.MountFile]::new([LegendaryExplorerCore.Packages.MEGame]::LE3)
    $mount.MountFlags = [LegendaryExplorerCore.GameFilesystem.MountFlag]::new(
        [LegendaryExplorerCore.GameFilesystem.EME3MountFileFlag]::LoadsInSingleplayer)
    $mount.MountPriority = 19374
    $mount.TLKID = 73819370
    $stream = [IO.MemoryStream]::new()
    $mount.WriteMountFileToStream($stream)
    $entries["$cooked/Mount.dlc"] = $stream.ToArray()
    $stream.Dispose()

    # The default-mode hint switch appears only if Manual or Reveal was installed.
    # Explicit per-save overrides have their own switches in both configurations.
    $files = [Collections.Generic.Dictionary[string,string]]::new()
    $menu = Read-Source 'BioUI.xml'
    $placeholder = '        <!-- @manual-default -->'
    $files.Add('BioUI.xml', $menu.Replace($placeholder, (Read-Source 'ManualDefault.xml')))
    $stream = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::CompileFromMemory($files)
    $entries["Hints/Default_$folder.bin"] = $stream.ToArray()
    $stream.Dispose()
    $files['BioUI.xml'] = $menu.Replace($placeholder, '')
    $stream = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::CompileFromMemory($files)
    $entries["$cooked/Default_$folder.bin"] = $stream.ToArray()
    $stream.Dispose()
    $files['BioUI.xml'] = $menu -replace '(?s)<Sections>.*</Sections>', '<Sections/>'
    $stream = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::CompileFromMemory($files)
    $entries["Restore/Default_$folder.bin"] = $stream.ToArray()
    $stream.Dispose()

    # Use English fallback text with the correct locale metadata for each LE3 TLK.
    $locales = [ordered]@{ INT='en-us'; DEU='de-de'; ESN='es-es'; FRA='fr-fr';
        ITA='it-it'; JPN='jp-jp'; POL='pl-pl'; RUS='ru-ru' }
    $text = (Read-Source 'strings.json') | ConvertFrom-Json -AsHashtable
    foreach ($option in $options.Where({ $_.value -gt 0 })) {
        $nameId = 73819380 + 2 * ($option.value - 1)
        $text[[string]$nameId] = $option.label
        $text[[string]($nameId + 1)] = $option.description
    }
    foreach ($locale in $locales.Keys) {
        $strings = [Collections.Generic.List[LegendaryExplorerCore.TLK.TLKStringRef]]::new()
        foreach ($id in $text.Keys) {
            $strings.Add([LegendaryExplorerCore.TLK.TLKStringRef]::new([int]$id, $text[$id]))
        }
        $strings.Add([LegendaryExplorerCore.TLK.TLKStringRef]::new(73819371, $folder))
        $strings.Add([LegendaryExplorerCore.TLK.TLKStringRef]::new(73819372, $locales[$locale]))
        foreach ($gender in 'Male', 'Female') {
            $strings.Add([LegendaryExplorerCore.TLK.TLKStringRef]::new(73819373, $gender))
        }
        $stream = [LegendaryExplorerCore.TLK.ME2ME3.HuffmanCompression]::SaveToTlkStream($strings)
        $entries["$cooked/${folder}_$locale.tlk"] = $stream.ToArray()
        $stream.Dispose()
    }
}
