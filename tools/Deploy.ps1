#requires -Version 7.6
# Run in a fresh Windows pwsh process. Never install anything or launch the game.
[CmdletBinding()]
param([string]$Game)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot
$pwsh = Join-Path $PSHOME 'pwsh.exe'
$stage = & $pwsh -NoProfile -NonInteractive -File "$PSScriptRoot/Build.ps1"
if ($LASTEXITCODE) { throw 'Could not stage mod' }

# Use M3's own disk parser, preflight, deployment checks and archive worker.
# Its CLI can compile individual merges but does not expose Deploy Mod.
. "$PSScriptRoot/M3.ps1"
Import-ModManager
$gameId = [LegendaryExplorerCore.Packages.MEGame]::LE3
$mod = [ME3TweaksModManager.modmanager.objects.mod.Mod]::new((Join-Path $stage 'moddesc.ini'), $gameId, $false)
if (!$mod.ValidMod) { throw "Mod Manager rejected the staged mod. $($mod.LoadFailedReason)" }
if (![ME3TweaksModManager.modmanager.deployment.ArchiveDeployment]::CanDeployMod($mod)) {
    throw 'M3 cannot deploy this mod in the current environment. Check the LE3 backup in Mod Manager.'
}
if ($Game) {
    $gameDir = (Resolve-Path -LiteralPath $Game).Path
    if (!(Test-Path -LiteralPath "$gameDir/Binaries/Win64/MassEffect3.exe")) { throw 'Expected the LE3 game directory' }
    [LegendaryExplorerCore.Compression.OodleHelper]::LoadOodleDll("$gameDir\Binaries\Win64\oo2core_8_win64.dll")
    [LegendaryExplorerCore.LegendaryExplorerCoreLib]::InitLib([Threading.Tasks.TaskScheduler]::Default, $null, $null, @('LE3'), $false)
    [LegendaryExplorerCore.GameFilesystem.LE3Directory]::DefaultGamePath = $gameDir
    $target = [ME3TweaksCoreWPF.Targets.GameTargetWPF]::new($gameId, $gameDir, $false, $false, $false, $false)
    $reason = $target.ValidateTarget($false)
    if (!$target.IsValid) { throw "M3 cannot validate the game target. $reason" }
} else {
    # All assets here are script merges, TLKs and configuration. M3's checks
    # can run on an empty test target. Actual game bytecode needs Test-Game.ps1.
    Write-Host 'M3 offline validation using an empty test target'
    $empty = [IO.Directory]::CreateDirectory((Join-Path $root ".work/empty-$([guid]::NewGuid())")).FullName
    $target = [ME3TweaksCoreWPF.Targets.GameTargetWPF]::new($gameId, $empty, $false, $false, $true, $true)
}
$panel = [ME3TweaksModManager.modmanager.usercontrols.ArchiveDeploymentPanel]::new($mod)
$panel.MultithreadedCompression = $false
$validation = [ME3TweaksModManager.modmanager.objects.deployment.DeploymentValidationTarget]::new(
    $panel, $gameId, [ME3TweaksCoreWPF.Targets.GameTargetWPF[]]@($target))
if (!$validation.SelectedTarget) { throw 'M3 could not select the LE3 validation target.' }
$checks = [ME3TweaksModManager.modmanager.objects.deployment.EncompassingModDeploymentCheck]::new($mod, $validation)
$panel.ModsInDeployment.Add($checks)
$checks.RunChecks()
if (!$checks.DeploymentChecklistItems.Count -or $checks.CheckCancelled) { throw 'M3 preflight incomplete' }
foreach ($item in $checks.DeploymentChecklistItems) {
    Write-Host "M3 - $($item.ItemText)"
    foreach ($note in @($item.GetInfoWarnings()) + @($item.GetSignificantIssues())) { Write-Warning $note.Message }
    if (!$item.CheckDone -or $item.DeploymentBlocking) {
        throw "M3 preflight failed. $($item.ItemText) $($item.GetBlockingErrors().Message -join ' ')"
    }
}

$version = $mod.ModVersionString
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Unexpected version' }
$name = "No-Fuel-Gathering-LE3-$version.7z"
$work = Join-Path $root ".work/deploy-$([guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory($work)
$archive = Join-Path $work $name
$job = [ComponentModel.DoWorkEventArgs]::new($archive)
$worker = $panel.GetType().GetMethod('Deployment_BackgroundThread', [Reflection.BindingFlags]'Instance,NonPublic')
# This pinned M3 worker sets OperationText after validating the archive, then
# unconditionally launches Explorer. Finish at that synchronous notification.
# A .NET handler also works on the worker's background progress threads.
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
public sealed class ArchiveValidated : Exception
{
    public static void Watch(INotifyPropertyChanged panel, string success)
    {
        if (String.IsNullOrWhiteSpace(success)) throw new ArgumentException("Missing M3 success message");
        var status = panel.GetType().GetProperty("OperationText");
        panel.PropertyChanged += (sender, change) => {
            if (change.PropertyName == "OperationText" && (string)status.GetValue(sender) == success)
                throw new ArchiveValidated();
        };
    }
}
'@
$success = [Windows.Application]::Current.Resources['string_deploymentSucceeded']
[ArchiveValidated]::Watch($panel, $success)
# Check the callback before starting any work. Fail closed if the UI contract changes.
$previous = $panel.OperationText
try {
    $panel.OperationText = $success
    throw 'M3 did not signal completion synchronously. Refusing to open Explorer.'
} catch {
    if ($_.Exception.GetBaseException() -isnot [ArchiveValidated]) { throw }
}
$panel.OperationText = $previous
try {
    $worker.Invoke($panel, @($null, $job))
    throw "M3 did not complete archive validation. $($panel.OperationText)"
} catch {
    if ($_.Exception.GetBaseException() -isnot [ArchiveValidated]) { throw }
}
if ($panel.OperationText -cne $success -or !(Test-Path -LiteralPath $archive -PathType Leaf)) {
    throw 'Mod Manager deployment failed'
}
Write-Host "M3 - $($panel.OperationText) (no Explorer window)"

# M3 assigns wall-clock timestamps during deployment, even with fixed input times.
# Remove only those fields via M3's bundled 7-Zip. Never recompress the mod.
function Get-StreamHash([string]$path, $archiveInfo) {
    # 7z starts its packed streams after the 32-byte signature header. The
    # extractor's Headers Size includes the signature and the end metadata.
    $headers = ($archiveInfo.ArchiveProperties | Where-Object Name -CEQ 'Headers Size').Value
    $bytes = [IO.File]::ReadAllBytes($path)
    if ($headers -lt 32 -or $headers -ge $bytes.Length) { throw 'Unexpected 7z header length' }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [Convert]::ToHexString($sha.ComputeHash($bytes, 32, ($bytes.Length - $headers))) }
    finally { $sha.Dispose() }
}

$names = [Collections.Generic.Dictionary[int,string]]::new()
$reader = [SevenZip.SevenZipExtractor]::new($archive)
try {
    $packed = Get-StreamHash $archive $reader
    foreach ($entry in $reader.ArchiveFileData) { $names.Add($entry.Index, $entry.FileName) }
} finally { $reader.Dispose() }
$editor = [SevenZip.SevenZipCompressor]::new()
foreach ($parameter in 'tm','tc','ta','mt') { $editor.CustomParameters.Add($parameter, 'off') }
# Passing the original names for every index lets 7-Zip update the metadata in place.
$editor.ModifyArchive($archive, $names, '')
$reader = [SevenZip.SevenZipExtractor]::new($archive)
try {
    if ($packed -cne (Get-StreamHash $archive $reader)) { throw 'M3 packed streams changed' }
} finally { $reader.Dispose() }
Write-Host 'PASS timestamps removed with original M3 packed streams intact'

# Reopen the 7z through the same Mod constructor as the archive importer. Verify
# every file against a fresh build before exposing the archive in dist.
& $pwsh -NoProfile -NonInteractive -File "$root/tests/Test.ps1" -Archive $archive
if ($LASTEXITCODE) { throw 'Deployed archive validation failed' }
$dist = [IO.Directory]::CreateDirectory((Join-Path $root 'dist')).FullName
$output = Join-Path $dist $name
[IO.File]::Copy($archive, $output, $true)
$digest = (Get-FileHash -LiteralPath $output).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$output.sha256", "$digest  $name" + [char]10)
Write-Host "Verified $name ($digest)"
$output
