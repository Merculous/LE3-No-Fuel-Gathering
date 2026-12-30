#requires -Version 7.6
# These checks run on a clean Windows runner without Mass Effect installed.
[CmdletBinding()]
param([string]$Archive)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/Read-Release.ps1"
. "$PSScriptRoot/Test-Behavior.ps1"

function Assert-Check([bool]$ok, [string]$what) {
    if (!$ok) { throw "Check failed - $what" }
}

function Assert-SameFiles($expected, $actual) {
    Assert-Check ($expected.Count -eq $actual.Count) 'file count changed'
    foreach ($name in $expected.Keys) {
        Assert-Check ($actual.Contains($name) -and
            [Linq.Enumerable]::SequenceEqual[byte]($expected[$name], $actual[$name])) "identical contents for $name"
    }
}

$build = Join-Path $PSScriptRoot '../tools/Build.ps1'
$first = Read-ModFiles (& $build)
$path = & $build
$release = Read-Release $path
Assert-SameFiles $first $release.Files
if ($Archive) {
    $path = (Resolve-Path -LiteralPath $Archive).Path
    $release = Read-Release $path
    Assert-SameFiles $first $release.Files
    Write-Host "PASS all $($first.Count) deployed files match the staged mod"
}
& "$PSHOME/pwsh.exe" -NoProfile -NonInteractive -STA -File "$PSScriptRoot/Test-Installer.ps1" -Path $path
if ($LASTEXITCODE) { throw 'M3 installer validation failed' }
$ini = $release.Descriptor
Assert-Check ($ini -cmatch '(?m)^moddev = Merculous\r?$' -and $ini.Contains('GPT 6.3 Astra')) 'author and code assistance credits'
$expected = [ordered]@{ Galaxy=1; Travel=2; System=3; Reveal=4; Manual=5; Restore=0 }
Assert-Check (!(Compare-Object @($release.Modes.Keys) @($expected.Keys) -CaseSensitive)) 'exact installer modes'
Assert-Check ($ini -match '(?m)^game = LE3\r?$' -and $ini -notmatch '(?m)^mergemods\s*=|@\w+@') 'LE3 alternates only'
Assert-Check ($ini.Contains('[CUSTOMDLC]') -and $ini.Contains('destdirs = DLC_MOD_NoFuelGathering')) 'settings DLC'
Assert-Check ($ini.Contains('Condition=COND_DLC_PRESENT,ConditionalDLC=DLC_MOD_LE3Patch,ModOperation=OP_NOTHING,OptionKey=NFGPatch') -and
              [regex]::Matches($ini,'DependsOnKeys="\+NFGPatch"').Count -eq 2) 'Community Patch detection'
Assert-Check ($ini -match '(?m)^cmmver = 9\.0\r?$') 'M3 v2 requirements'
Assert-Check ($ini -match 'ConditionalDLC=DLC_MOD_PersistentSettings,.*ModAltDLC=WithFov,') 'detect the Field of View page'
Assert-Check ($ini -match 'ModAltDLC=Restore,[^()]*DependsOnKeys="\+NFGRestore"') 'restore removes fuel controls'
Assert-Check ([regex]::Matches($ini, 'CheckedByDefault=True').Count -eq 1) 'exactly one default'
Assert-Check ([regex]::Matches($ini, 'OP_APPLY_MERGEMODS').Count -eq 6) 'exactly six mutually exclusive choices'
$targets = 'BioSFHandler_GalaxyMap.Initialize', 'SFXSystem.ObjectVisited'
foreach ($mode in $expected.Keys) {
    $checked = ($mode -eq 'Galaxy').ToString()
    Assert-Check ($ini -match ('OptionGroup="Fuel wrecks",OptionKey=NFG' + $mode +
        ',[^()]+CheckedByDefault=' + $checked + ',MergeFiles="' + $mode + '\.m3m"')) "selection for $mode"
    $manifest = $release.Modes[$mode]
    Assert-Check ($manifest.game -ceq 'LE3' -and $manifest.files.Count -eq 1 -and
                  $manifest.files[0].filename -ceq 'SFXGame.pcc') "$mode target"
    $changes = $manifest.files[0].changes
    $names = @($targets)
    if ($mode -ne 'Restore') { $names += 'NFG_FuelMode','NFG_FuelHints' }
    Assert-Check (($changes.entryname -join ',') -ceq ($names -join ',')) "$mode functions and option classes"
    Assert-Check (!$manifest.files[0].applytoalllocalizations) 'no localized game package changes'
    foreach ($change in $changes) {
        Assert-Check (!$change.propertyupdates -and !$change.disableconfigupdate -and !$change.assetupdate -and
            !$change.sequenceskipupdate -and !$change.addtoclassorreplace) 'only scripted changes'
        if ($change.classupdate) {
            $class = $change.entryname
            $code = $change.classupdate.scripttext
            $log = [LegendaryExplorerCore.UnrealScript.Compiling.Errors.MessageLog]::new()
            $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileOutlineAST($code, 'Class', $log, 'LE3')
            Assert-Check (!$log.HasErrors -and $result.Item1.Name -ceq $class -and
                $change.classupdate.assetname -ceq "$class.uc" -and $code.Contains('OptionIsAvailable()')) "slider class $class"
            Assert-Check (($code -replace 'SetInt\(54874, Saved, true\)', '') -notmatch 'SetInt|SetBool|SaveProfile|ConsoleCommand') 'per-save options only'
            continue
        }
        $code = $change.scriptupdate.scripttext
        $log = [LegendaryExplorerCore.UnrealScript.Compiling.Errors.MessageLog]::new()
        $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileOutlineAST($code, 'Function', $log, 'LE3')
        Assert-Check (!$log.HasErrors -and $result.Item1.Name -eq $change.entryname.Split('.')[1]) "UnrealScript signature $mode"
        $body = $code -replace '//[^\n]*', ''
        if ($mode -ne 'Restore' -and $change.entryname -eq $targets[0]) {
            Assert-Check ([regex]::Matches($body, 'SetBool\(54875, true, false, true\)').Count -eq 1) 'first-open flag'
            $body = $body.Replace('SetBool(54875, true, false, true)', '')
        }
        Assert-Check ($body -notmatch '\b(AwardFuel|CurrentFuel|OnSystemScan|SystemObjectScanned|ScanSystem|FeatureProbed|SetBool|SetInt|SaveProfile|ConsoleCommand)\b') 'no reward, scan or profile side effects'
        if ($mode -eq 'Restore') {
            Assert-Check ($body -notmatch 'SetVisited|GetGlobalVariables|SetSystemScannedState|AddNotification_Custom') 'clean restore'
        } else {
            Assert-Check ($body.Contains("mode = $($expected[$mode]);")) "fallback for $mode"
            Assert-Check ($body.Contains('GetInt(54874)') -and $body.Contains('if (clusterLeft > 0)')) 'per-save settings and hint suppression'
        }
    }
    Assert-Check ($changes[1].scriptupdate.scripttext -notmatch 'm_pGalaxyMap|\.Clusters\(') 'never sweep the galaxy on arrival'
}

# Read the binary menu configurations, mount and every localized talk table back.
$folder = 'DLC_MOD_NoFuelGathering'
$cooked = "$folder/CookedPCConsole"
$mount = [LegendaryExplorerCore.GameFilesystem.MountFile]::new()
$mount.LoadMountFileME3([IO.MemoryStream]::new($release.Dlc["$cooked/Mount.dlc"]))
Assert-Check ($mount.MountPriority -eq 19374 -and $mount.TLKID -eq 73819370 -and $mount.MountFlags.FlagValue -eq 8) 'single-player mount without save dependency'
Assert-Check ($release.Dlc.Count -eq 12) 'only mount, three config variants and eight text files'
$refs = [Collections.Generic.HashSet[int]]::new()
foreach ($variant in $cooked, 'WithFov', 'Restore') {
    $stream = [IO.MemoryStream]::new($release.Dlc["$variant/Default_$folder.bin"])
    $assets = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::DecompileGame3ToMemory($stream)
    $xml = [xml]$assets['BioUI.xml']
    if ($variant -eq 'Restore') {
        Assert-Check (!$xml.SelectNodes('//Property').Count) 'restore hides all menu actions'
        continue
    }
    $section = $xml.SelectSingleNode('//Section[@name="sfxgame.biosfhandler_options"]')
    $rows = $section.SelectNodes('Property[@name="textslideroptions"]/Value[@type="3"]')
    Assert-Check ($rows.Count -eq 2) "mode and hint sliders for $variant"
    Assert-Check ($rows[0].InnerText -match 'OPTION_CONTENT_2.*SFXGame.NFG_FuelMode' -and
                  $rows[1].InnerText -match 'OPTION_CONTENT_3.*SFXGame.NFG_FuelHints') 'slider classes'
    $page = $section.SelectSingleNode('Property[@name="optionpages"]')
    if ($variant -eq 'WithFov') {
        Assert-Check ($page.SelectSingleNode('Value[@type="4"]').InnerText -ceq '(label=3402311, story=3402312, options=(OPTION_CONTENT_1) )') 'replace the existing FOV page only'
        Assert-Check ($page.SelectSingleNode('Value[@type="3"]').InnerText -match 'options=\(OPTION_CONTENT_1,OPTION_CONTENT_2,OPTION_CONTENT_3\)') 'retain Field of View'
    } else {
        Assert-Check ($page.InnerText -match 'options=\(OPTION_CONTENT_2,OPTION_CONTENT_3\)') 'standalone menu'
    }
    foreach ($match in [regex]::Matches($section.OuterXml, '73819\d{3}')) { [void]$refs.Add([int]$match.Value) }
}
foreach ($id in 73819398..73819405) { [void]$refs.Add($id) }
foreach ($lang in 'INT','DEU','ESN','FRA','ITA','JPN','POL','RUS') {
    $buffer = [IO.MemoryStream]::new($release.Dlc["$cooked/${folder}_$lang.tlk"])
    $tlk = [LegendaryExplorerCore.TLK.ME2ME3.ME2ME3TalkFile]::new($buffer, $lang)
    Assert-Check ($tlk.FindDataById(73819371,$false,$true,$true) -ceq $folder) "DLC name $lang"
    foreach ($id in $refs) {
        Assert-Check (![string]::IsNullOrWhiteSpace($tlk.FindDataById($id,$false,$true,$true))) "TLK $lang missing $id"
    }
}
Write-Host 'PASS installer, M3 and editor script outlines, DLC, menu choices, TLKs and reproducibility'
Test-Behavior $release
