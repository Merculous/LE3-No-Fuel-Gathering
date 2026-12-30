#requires -Version 7.6
# Windows only. Compile the archive in memory, without saving any game package.
[CmdletBinding()]
param(
    [string]$Game = $env:LE3_GAME,
    [string]$Archive,
    [string]$Explorer = (Join-Path $PSScriptRoot '../.tools/lex'),
    [switch]$Editor,
    [switch]$Inventory
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/Read-Release.ps1"
if (!$IsWindows -or !$Game) { throw 'Pass -Game pointing to the Windows Legendary Edition Game\ME3 directory.' }
$Game = (Resolve-Path -LiteralPath $Game).Path
$cooked = Join-Path $Game 'BioGame/CookedPCConsole'
$source = Join-Path $cooked 'SFXGame.pcc'
if (!$Archive) {
    $Archive = & "$PSHOME/pwsh.exe" -NoProfile -NonInteractive -File "$PSScriptRoot/../tools/Build.ps1"
    if ($LASTEXITCODE) { throw 'Staging failed' }
}
$release = Read-Release $Archive

# M3 ships a different parser than the standalone editor. Use the installation
# compiler by default and keep the editor check in its own process.
if ($Editor) {
    $library = Join-Path $Explorer 'LegendaryExplorerCore.dll'
    if ((Get-FileHash -LiteralPath $library).Hash -ne 'B8A90595E9C57F372A55B65E121AB7697416DFE496FB7B130FBD0E0F3D76715E') {
        throw 'Expected Legendary Explorer Core 6.6.0.6689. Run tools/Setup.ps1.'
    }
    [void][Reflection.Assembly]::LoadFrom((Resolve-Path $library).Path)
} else {
    . "$PSScriptRoot/../tools/M3.ps1"
    Import-ModManager
}
Write-Host "Compiling with $([LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler].Assembly.FullName)"
[LegendaryExplorerCore.Compression.OodleHelper]::LoadOodleDll((Join-Path $Game 'Binaries/Win64/oo2core_8_win64.dll'))
[LegendaryExplorerCore.LegendaryExplorerCoreLib]::InitLib([Threading.Tasks.TaskScheduler]::Default, $null, $null, @('LE3'), $false)
[LegendaryExplorerCore.GameFilesystem.LE3Directory]::DefaultGamePath = $Game
$options = [LegendaryExplorerCore.UnrealScript.UnrealScriptOptionsPackage]::new()
$options.GamePathOverride = $Game
$before = (Get-FileHash -LiteralPath $source).Hash
$allowed = [LegendaryExplorerCore.Packages.CloningImportingAndRelinking.EntryImporter]::FilesSafeToImportFrom('LE3')
if ('SFXGame.pcc' -notin $allowed) { throw 'Unexpected merge target' }

function Open-ScriptPackage([IO.Stream]$stream) {
    $stream.Position = 0
    $package = [LegendaryExplorerCore.Packages.MEPackageHandler]::OpenMEPackageFromStream($stream, $source, $false)
    if ($package.Game.ToString() -ne 'LE3') { throw 'This game is not LE3' }
    $package
}

function Test-Scripts($mode, [IO.Stream]$inputStream) {
    $package = Open-ScriptPackage $inputStream
    $fileLib = [LegendaryExplorerCore.UnrealScript.FileLib]::new($package)
    try {
        $changes = $release.Modes[$mode].files[0].changes
        $first = $true
        foreach ($change in $changes) {
            $name = $change.entryname
            $export = $package.FindExport($name)
            if (!$change.classupdate -and (!$export -or $export.ClassName -ne 'Function')) { throw "Missing function $name" }
            # Mirror M3's ScriptUpdate1 path, including a symbol refresh between edits.
            $ok = if ($first) { $fileLib.Initialize($options, $false) } else { $fileLib.ReInitializeFile($options) }
            if (!$ok) { throw "FileLib failed on $name. $($fileLib.InitializationLog.AllErrors)" }
            $first = $false
            if ($change.classupdate) {
                $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileClass(
                    $package, $change.classupdate.scripttext, $fileLib, $options, $export, $null, $null, $name)
            } else {
                $result = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::CompileFunction(
                    $export, $change.scriptupdate.scripttext, $fileLib, $options)
            }
            if ($result.Item2.HasErrors) { throw "$mode $name failed. $($result.Item2.AllErrors)" }
        }
        $bytes = $package.SaveToStream($false, $true, $true)
        $copy = Open-ScriptPackage $bytes
        $reader = [LegendaryExplorerCore.UnrealScript.FileLib]::new($copy)
        try {
            foreach ($change in $changes) {
                $name = $change.entryname
                $export = $copy.FindExport($name)
                $script = [LegendaryExplorerCore.UnrealScript.UnrealScriptCompiler]::DecompileExport($export, $reader, $options).Item2
                if ($change.classupdate) {
                    if ($script -notmatch "class $name extends SFXGUI_OptionsObject" -or $script -notmatch 'SaveOption' -or
                        $script -notmatch 'SetInt\(54874,' -or $script -notmatch 'ConstructTextSliderOption') { throw "Incomplete class $name" }
                    continue
                }
                if (!$script -or $script -notmatch ('function ' + $name.Split('.')[1] + '\(')) {
                    throw "$name could not be read after serialization"
                }
                $expected = $change.scriptupdate.scripttext
                foreach ($token in 'SetVisited','SetSystemScannedState','UpdateUITitle','Super.ObjectVisited','SpawnSystemScanMarker','m_bInitialized','AddNotification_Custom','SetBool','54875') {
                    if ($script.Contains($token) -ne $expected.Contains($token)) { throw "$name lost or retained $token" }
                }
                if ($expected -match 'mode = (\d+);') {
                    if ($script -notmatch "mode = $($Matches[1]);") { throw "Incorrect mode in $name" }
                }
            }
        } finally {
            $reader.Dispose()
            $copy.Dispose()
        }
        Write-Host "PASS $mode - compiled, serialized and reopened all $($changes.Count) changes"
        return $bytes
    } finally {
        $fileLib.Dispose()
        $package.Dispose()
    }
}

# Chain installations as well as testing clean input, to exercise option changes and restore.
$original = [IO.MemoryStream]::new([IO.File]::ReadAllBytes($source), $false)
try {
    foreach ($mode in $release.Modes.Keys) {
        $compiled = Test-Scripts $mode $original
        $compiled.Dispose()
    }
    Write-Host 'Testing successive changes on the same in-memory package'
    $previous = $original
    foreach ($mode in 'System', 'Travel', 'Galaxy', 'Manual', 'Reveal', 'Restore') {
        $next = Test-Scripts $mode $previous
        $previous.Dispose()
        $previous = $next
    }
    $previous.Dispose()
} finally {
    $original.Dispose()
    if ((Get-FileHash -LiteralPath $source).Hash -ne $before) { throw 'Source package changed during the test' }
}
Write-Host "SFXGame.pcc unchanged ($before)"
& "$PSScriptRoot/Test-Maps.ps1" -Game $Game -Inventory:$Inventory
