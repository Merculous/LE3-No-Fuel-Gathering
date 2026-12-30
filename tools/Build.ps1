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
$dist = Join-Path $root 'dist'
[void][IO.Directory]::CreateDirectory($dist)

function Read-Source([string]$name) {
    [IO.File]::ReadAllText((Join-Path $src $name)).Replace("`r`n", "`n").TrimEnd()
}

function New-MergeManifest([int]$defaultMode) {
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
        }
        # UnrealScript requires all locals at the beginning of the function.
        $lines = ($sections -join "`n") -split "`n"
        $locals = ($lines -match '^    local ') -join "`n"
        $body = ($lines -notmatch '^    local ') -join "`n"
        $code = $code.Replace('    // @locals', $locals).Replace("    // @$($event.ToLowerInvariant())", $body)
        if ($code -match '@\w+') { throw "Unresolved placeholder in $functionName" }
        [ordered]@{
            entryname = $path
            scriptupdate = [ordered]@{ scriptfilename = "$functionName.uc"; scripttext = "$code`n" }
        }
    }
    [ordered]@{ game = 'LE3'; files = @([ordered]@{ filename = 'SFXGame.pcc'; changes = @($changes) }) }
}

function ConvertTo-MergeBytes($manifest) {
    # M3M v1 uses an Unreal UTF-16LE string. The negative length includes its NUL.
    $json = ConvertTo-Json -InputObject $manifest -Depth 10 -Compress
    $stream = [IO.MemoryStream]::new()
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([Text.Encoding]::ASCII.GetBytes('M3MM'))
        $writer.Write([byte]1)
        $writer.Write([int](-1 - $json.Length))
        $writer.Write([Text.Encoding]::Unicode.GetBytes($json))
        $writer.Write([int16]0)
        $writer.Write([int]0) # No embedded assets
        return ,$stream.ToArray()
    } finally {
        $writer.Dispose()
    }
}

$options = (Read-Source 'options.json') | ConvertFrom-Json
if (@($options.Where({ $_.default })).Count -ne 1) { throw 'Select one default mode' }
$entries = [ordered]@{}
$alternates = foreach ($option in $options) {
    $id = $option.id
    if ($id -cnotmatch '^[A-Za-z]+$' -or $entries.Contains("MergeMods/$id.m3m")) { throw "Invalid mode $id" }
    if (($option.label + $option.description) -match '["\r\n]') { throw "Invalid option text for $id" }
    $entries["MergeMods/$id.m3m"] = ConvertTo-MergeBytes (New-MergeManifest $option.value)
    $requirement = if ($id -in 'Reveal','Manual') {
        'DependsOnKeys="+NFGPatch",DependsOnMetAction=ACTION_ALLOW_SELECT,DependsOnNotMetAction=ACTION_DISALLOW_SELECT,'
    } else { '' }
    '(Condition=COND_MANUAL,ModOperation=OP_APPLY_MERGEMODS,OptionGroup="Fuel wrecks",' +
    'OptionKey=NFG' + $id + ',' + $requirement + 'SortIndex=' + $entries.Count + ',FriendlyName="' + $option.label + '",Description="' + $option.description +
    '",CheckedByDefault=' + $option.default.ToString() + ',MergeFiles="' + $id + '.m3m")'
}
$descriptor = (Read-Source 'moddesc.ini').Replace('@OPTIONS@', '(' + ($alternates -join ',') + ')')
$descriptor = $descriptor.Replace('@MENU@', (Get-MenuAlternates))
Add-MenuFiles $entries $options
if ($descriptor -notmatch '(?m)^modver = (\d+\.\d+\.\d+)$') { throw 'Invalid modver in moddesc.ini' }
$version = $Matches[1]
$entries['moddesc.ini'] = [Text.Encoding]::UTF8.GetBytes($descriptor.Replace("`n", "`r`n") + "`r`n")
$entries['LICENSE.txt'] = [Text.Encoding]::UTF8.GetBytes(
    "No Fuel Gathering is licensed under GPL-3.0-or-later.`n" +
    "Distribute the matching source ZIP with this installer.`n`n" +
    [IO.File]::ReadAllText((Join-Path $root 'LICENSE')).Replace("`r`n", "`n"))

# Explicit allowlist, fixed timestamps and stored entries keep the archive reproducible.
$buffer = [IO.MemoryStream]::new()
$archive = [IO.Compression.ZipArchive]::new($buffer, 'Create', $true)
try {
    foreach ($path in $entries.Keys) {
        $entry = $archive.CreateEntry($path, [IO.Compression.CompressionLevel]::NoCompression)
        $entry.LastWriteTime = [DateTimeOffset]::new(2020, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
        $entry.ExternalAttributes = 0
        $stream = $entry.Open()
        try { $stream.Write($entries[$path], 0, $entries[$path].Length) }
        finally { $stream.Dispose() }
    }
} finally {
    $archive.Dispose()
}
$file = "No-Fuel-Gathering-LE3-$version.zip"
$path = Join-Path $dist $file
[IO.File]::WriteAllBytes($path, $buffer.ToArray())
$buffer.Dispose()
$digest = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$path.sha256", "$digest  $file`n")
Write-Host "Built $file ($digest)"
$path
