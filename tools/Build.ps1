#requires -Version 7.6
# Build without a game, mod library or network access.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot
. "$PSScriptRoot/Menu.ps1"
Import-ExplorerCore
$src = Join-Path $root 'src'

function Read-Source([string]$name) {
    [IO.File]::ReadAllText((Join-Path $src $name)).Replace("`r`n", "`n").TrimEnd()
}

function New-MergeManifest([int]$defaultMode, [string]$dir) {
    $changes = foreach ($path in 'BioSFHandler_GalaxyMap.Initialize', 'SFXSystem.ObjectVisited') {
        $functionName = $path.Split('.')[1]
        $event = if ($functionName -eq 'Initialize') { 'Open' } else { 'Arrival' }
        $code = Read-Source "$functionName.uc"
        $sections = @()
        if ($defaultMode -ne 0) {
            $marker = $viewCheck = ''
            if ($event -eq 'Open') {
                $marker = Read-Source 'Reveal.uc'
                $viewCheck = ' && view == 3'
            }
            $sections += Read-Source 'Locals.uc'
            $sections += (Read-Source 'Mode.uc').Replace('@DEFAULT@', $defaultMode.ToString())
            $sections += Read-Source "$event.uc"
            $sections += (Read-Source 'Wrecks.uc').Replace('            // @marker', $marker)
            $sections += (Read-Source 'Hints.uc').Replace('@IN_SYSTEM@', $viewCheck)
            $sections += Read-Source 'Collected.uc'
            if ($event -eq 'Open') { $sections += Read-Source 'Welcome.uc' }
        }
        # UnrealScript requires all locals at the beginning of the function.
        $lines = ($sections -join "`n") -split "`n"
        $locals = ($lines -match '^    local ') -join "`n"
        $body = ($lines -notmatch '^    local ') -join "`n"
        $code = $code.Replace('    // @locals', $locals).Replace("    // @$($event.ToLowerInvariant())", $body)
        if ($code -match '@\w+') { throw "Unresolved placeholder in $functionName" }
        [IO.File]::WriteAllText("$dir/$functionName.uc", "$code`n")
        [ordered]@{
            entryname = $path
            scriptupdate = [ordered]@{ scriptfilename = "$functionName.uc" }
        }
    }
    if ($defaultMode -ne 0) {
        foreach ($class in 'NFG_FuelMode','NFG_FuelHints') {
            $hint = ($class -eq 'NFG_FuelHints').ToString().ToLowerInvariant()
            $script = (Read-Source 'Option.uc').Replace('@CLASS@',$class).Replace('@HINT@',$hint)
            [IO.File]::WriteAllText("$dir/$class.uc", "$script`n")
            $changes += [ordered]@{ entryname = $class; classupdate = [ordered]@{ assetname = "$class.uc" } }
        }
    }
    [ordered]@{ game = 'LE3'; files = @([ordered]@{ filename = 'SFXGame.pcc'; changes = @($changes) }) }
}

$compiler = Join-Path $root '.work/compiler'
$options = (Read-Source 'options.json') | ConvertFrom-Json
if (@($options.Where({ $_.default })).Count -ne 1) { throw 'Select one default mode' }
$entries = [ordered]@{}
$alternates = foreach ($option in $options) {
    $id = $option.id
    if ($id -cnotmatch '^[A-Za-z]+$' -or $entries.Contains("MergeMods/$id.m3m")) { throw "Invalid mode $id" }
    if (($option.label + $option.description) -match '["\r\n]') { throw "Invalid option text for $id" }
    $dir = [IO.Directory]::CreateDirectory((Join-Path $compiler $id)).FullName
    $manifest = New-MergeManifest $option.value $dir
    [IO.File]::WriteAllText("$dir/$id.json", (ConvertTo-Json -InputObject $manifest -Depth 10))
    $entries["MergeMods/$id.m3m"] = $null
    $requirement = if ($id -in 'Reveal','Manual') {
        'DependsOnKeys="+NFGPatch",DependsOnMetAction=ACTION_ALLOW_SELECT,DependsOnNotMetAction=ACTION_DISALLOW_SELECT,'
    } else { '' }
    '(Condition=COND_MANUAL,ModOperation=OP_APPLY_MERGEMODS,OptionGroup="Fuel wrecks",' +
    'OptionKey=NFG' + $id + ',' + $requirement + 'FriendlyName="' + $option.label + '",Description="' + $option.description +
    '",CheckedByDefault=' + $option.default.ToString() + ',MergeFiles="' + $id + '.m3m")'
}
& "$PSHOME/pwsh.exe" -NoProfile -NonInteractive -STA -File "$PSScriptRoot/Compile.ps1" -Directory $compiler | Out-Host
if ($LASTEXITCODE) { throw 'M3 merge compilation failed' }
foreach ($option in $options) {
    $id = $option.id
    $entries["MergeMods/$id.m3m"] = [IO.File]::ReadAllBytes("$compiler/$id/$id.m3m")
}
$descriptor = (Read-Source 'moddesc.template.ini').Replace('@OPTIONS@', '(' + ($alternates -join ',') + ')')
$descriptor = $descriptor.Replace('@MENU@', (Get-MenuAlternates))
Add-MenuFiles $entries $options
if ($descriptor -notmatch '(?m)^modver = (\d+\.\d+\.\d+)$') { throw 'Invalid modver in moddesc.ini' }
$version = $Matches[1]
$entries['moddesc.ini'] = [Text.Encoding]::UTF8.GetBytes($descriptor.Replace("`n", "`r`n") + "`r`n")
$entries['LICENSE.txt'] = [Text.Encoding]::UTF8.GetBytes(
    "No Fuel Gathering is licensed under GPL-3.0-or-later.`n" +
    "Distribute the matching source ZIP with this installer.`n`n" +
    [IO.File]::ReadAllText((Join-Path $root 'LICENSE')).Replace("`r`n", "`n"))

# Stage loose files only. Mod Manager owns archive layout and compression.
$stage = Join-Path $root ".work/stage/No Fuel Gathering $version"
foreach ($name in $entries.Keys) {
    $path = Join-Path $stage $name
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
    [IO.File]::WriteAllBytes($path, $entries[$name])
    [IO.File]::SetLastWriteTimeUtc($path, [datetime]::new(2020, 1, 1, 0, 0, 0, [DateTimeKind]::Utc))
}
if (@(Get-ChildItem -LiteralPath $stage -File -Force -Recurse).Count -ne $entries.Count) {
    throw "Unexpected files in $stage. Inspect the staging directory before rebuilding."
}
$stage
