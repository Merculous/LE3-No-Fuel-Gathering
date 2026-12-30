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
    # The Patch's optional FOV page is a single array entry. Keep its original option.
    $items += '(Condition=COND_DLC_PRESENT,ConditionalDLC=DLC_MOD_PersistentSettings,ModOperation=OP_ADD_FOLDERFILES_TO_CUSTOMDLC,OptionKey=NFGWithFov,ModAltDLC=WithFov,ModDestDLC=DLC_MOD_NoFuelGathering/CookedPCConsole,Hidden=True,FriendlyName="Preserve Field of View",Description="Add the controls alongside Field of View.")'
    $items += '(Condition=COND_MANUAL,ModOperation=OP_ADD_FOLDERFILES_TO_CUSTOMDLC,OptionKey=NFGMenuRestore,ModAltDLC=Restore,ModDestDLC=DLC_MOD_NoFuelGathering/CookedPCConsole,Hidden=True,FriendlyName="Remove menu",Description="Remove the fuel options.",DependsOnKeys="+NFGRestore",DependsOnMetAction=ACTION_DISALLOW_SELECT_CHECKED,DependsOnNotMetAction=ACTION_DISALLOW_SELECT)'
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

    $files = [Collections.Generic.Dictionary[string,string]]::new()
    $menu = Read-Source 'BioUI.xml'
    $withFov = '<Property name="optionpages"><Value type="4">(label=3402311, story=3402312, options=(OPTION_CONTENT_1) )</Value><Value type="3">(label=3402311, story=3402312, options=(OPTION_CONTENT_1,OPTION_CONTENT_2,OPTION_CONTENT_3))</Value></Property>'
    $standalone = '<Property name="optionpages" type="3">(label=73819392,story=73819393,options=(OPTION_CONTENT_2,OPTION_CONTENT_3))</Property>'
    $files.Add('BioUI.xml', $menu.Replace('@PAGE@', $withFov))
    $stream = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::CompileFromMemory($files)
    $entries["WithFov/Default_$folder.bin"] = $stream.ToArray()
    $stream.Dispose()
    $files['BioUI.xml'] = $menu.Replace('@PAGE@', $standalone)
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
