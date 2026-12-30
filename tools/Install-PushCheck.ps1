#requires -Version 5.1
# Copy a known hook into this clone only. No global config or background process.
[CmdletBinding()]
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if ($env:OS -ne 'Windows_NT') { throw 'Run this on Windows with Git for Windows.' }
$custom = git -C $root config --get core.hooksPath
if ($LASTEXITCODE -ne 1) { throw "Cannot use the default Git hooks folder. Check core.hooksPath ($custom)." }
$folder = git -C $root rev-parse --path-format=absolute --git-path hooks
if ($LASTEXITCODE) { throw 'Run in a Git checkout.' }
$folder = [IO.Directory]::CreateDirectory($folder).FullName
if ((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Expected a regular Git hooks directory.'
}
$hook = Join-Path $folder 'pre-push'
$helper = Join-Path $folder 'nfg-check-push.ps1'
$launcher = @'
#!/bin/sh
# No Fuel Gathering pre-push check
set -eu
exec powershell.exe -NoLogo -NoProfile -NonInteractive -File "$(dirname "$0")/nfg-check-push.ps1" >&2
'@
$launcher = $launcher.Replace([string][char]13, '') + [char]10
$script = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Check-Push.ps1'))
foreach ($path in $hook, $helper) {
    if (!(Test-Path -LiteralPath $path)) { continue }
    $item = Get-Item -LiteralPath $path -Force
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Unexpected path $path" }
    $expected = if ($path -eq $hook) { $launcher } else { $script }
    if ([IO.File]::ReadAllText($path) -cne $expected) { throw "Leaving the existing file untouched. Inspect $path" }
}
if ($Uninstall) {
    foreach ($path in $hook, $helper) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
    }
    Write-Host 'Removed the local No Fuel Gathering pre-push check.'
    return
}
[IO.File]::WriteAllText($helper, $script)
[IO.File]::WriteAllText($hook, $launcher)
Write-Host "Installed the Windows pre-push check at $hook"
