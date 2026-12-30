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
$expected = [ordered]@{ Galaxy=1; Travel=2; System=3; Reveal=4; Manual=5; Restore=0 }
Assert-Check (!(Compare-Object @($release.Modes.Keys) @($expected.Keys) -CaseSensitive)) 'exact installer modes'
Assert-Check ($ini -match '(?m)^game = LE3\r?$' -and $ini -notmatch '(?m)^mergemods\s*=|@\w+@') 'LE3 alternates only'
Assert-Check ($ini.Contains('[CUSTOMDLC]') -and $ini.Contains('destdirs = DLC_MOD_NoFuelGathering')) 'settings DLC'
Assert-Check ($ini.Contains('Condition=COND_DLC_PRESENT,ConditionalDLC=DLC_MOD_LE3Patch,ModOperation=OP_NOTHING,OptionKey=NFGPatch') -and
              [regex]::Matches($ini,'DependsOnKeys="\+NFGPatch"').Count -eq 2) 'Community Patch detection'
foreach ($id in 'Reveal','Manual','Restore') {
    $dir = if ($id -eq 'Restore') { 'Restore' } else { 'Hints' }
    Assert-Check ($ini -match "ModAltDLC=$dir,[^()]*DependsOnKeys=`"\+NFG$id`",DependsOnMetAction=ACTION_DISALLOW_SELECT_CHECKED") "menu for $id"
    if ($id -ne 'Restore') {
        Assert-Check ($ini.Contains('OptionKey=NFG' + $id + ',DependsOnKeys="+NFGPatch"')) "$id requires Mod Settings"
    }
}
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
    Assert-Check (($changes.entryname -join ',') -ceq ($targets -join ',')) "$mode functions"
    foreach ($change in $changes) {
        Assert-Check (($change.PSObject.Properties.Name -join ',') -ceq 'entryname,scriptupdate') 'script-only merge'
        $code = $change.scriptupdate.scripttext
        $log = [LegendaryExplorerCore.UnrealScript.Compiling.Errors.MessageLog]::new()
        $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileOutlineAST($code, 'Function', $log, 'LE3')
        Assert-Check (!$log.HasErrors -and $result.Item1.Name -eq $change.entryname.Split('.')[1]) "UnrealScript signature $mode"
        $body = $code -replace '//[^\n]*', ''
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
foreach ($variant in $cooked, 'Hints', 'Restore') {
    $stream = [IO.MemoryStream]::new($release.Dlc["$variant/Default_$folder.bin"])
    $assets = [LegendaryExplorerCore.Coalesced.CoalescedConverter]::DecompileGame3ToMemory($stream)
    $xml = [xml]$assets['BioUI.xml']
    $rows = @($xml.SelectNodes('//Section[@name="sfxgamecontent.sfxguidata_modsettings_root"]/Property[@name="modsettingitemarray"]/Value[@type="3"]'))
    if ($variant -eq 'Restore') {
        Assert-Check (!$xml.SelectNodes('//Property').Count) 'restore hides all menu actions'
        continue
    }
    $count = if ($variant -eq 'Hints') { 14 } else { 12 }
    Assert-Check ($rows.Count -eq $count) "menu row count for $variant"
    foreach ($row in $rows) {
        foreach ($match in [regex]::Matches($row.InnerText, 'srChoice(?:Name|Description)=(\d+)')) {
            [void]$refs.Add([int]$match.Groups[1].Value)
        }
    }
    $content = $rows.InnerText
    Assert-Check ($content[0].Contains('DisplayPlotBool=-54873,ApplySettingBools[0]=54873')) 'expand fuel settings'
    foreach ($id in 0..5) {
        $set = "ApplySettingInts[0]=(PlotIntId=54874,PlotIntValue=$id)"
        $actions = $content.Where({ $_.Contains('DisplayPlotBool=54873') -and $_.Contains($set) })
        Assert-Check ($actions.Count -eq 1 -and $actions[0].Contains('ApplySettingBools[0]=-54873')) "mode action $id"
    }
    foreach ($id in 0,1,2,3,4,5,10,14,15) {
        $visible = $id -in 4,5,14,15 -or ($variant -eq 'Hints' -and $id -in 0,10)
        $toggle = $content.Where({ $_.Contains("DisplayPlotInt=(PlotIntId=54874,PlotIntValue=$id)") })
        Assert-Check ($toggle.Count -eq [int]$visible) "hint visibility $variant / $id"
        if ($visible) {
            $next = if ($id -lt 10) { $id+10 } else { $id-10 }
            Assert-Check ($toggle[0].Contains("ApplySettingInts[0]=(PlotIntId=54874,PlotIntValue=$next)")) "hint action $id"
        }
    }
}
foreach ($lang in 'INT','DEU','ESN','FRA','ITA','JPN','POL','RUS') {
    $buffer = [IO.MemoryStream]::new($release.Dlc["$cooked/${folder}_$lang.tlk"])
    $tlk = [LegendaryExplorerCore.TLK.ME2ME3.ME2ME3TalkFile]::new($buffer, $lang)
    Assert-Check ($tlk.FindDataById(73819371,$false,$true,$true) -ceq $folder) "DLC name $lang"
    foreach ($id in $refs) {
        Assert-Check (![string]::IsNullOrWhiteSpace($tlk.FindDataById($id,$false,$true,$true))) "TLK $lang missing $id"
    }
}
Write-Host 'PASS installer, script outlines, DLC, menu choices, TLKs and reproducibility'
Test-Behavior $release
