#requires -Version 5.1
# Windows verification only. No git push, release credentials, game or installed M3.
[CmdletBinding()]
param([string]$Cache)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($env:OS -ne 'Windows_NT' -or ![Environment]::Is64BitProcess) { throw 'Use 64-bit PowerShell on Windows.' }
$root = Split-Path $PSScriptRoot
$sha = git -C $root rev-parse HEAD
if ($LASTEXITCODE -or $sha -cnotmatch '^[0-9a-f]{40}$') { throw 'Run in a Git checkout.' }
$tracked = git -C $root ls-tree --full-tree -r $sha
if ($LASTEXITCODE -or !$tracked) { throw 'Cannot read the source tree.' }
foreach ($entry in $tracked) {
    # The README artwork is the only tracked file in dist.
    if ($entry -cmatch '^100644 blob [0-9a-f]{40}\tdist/NexusMods/No-Fuel-Gathering-Thumbnail-Wide-Walkway\.png$') { continue }
    if ($entry -cnotmatch '^100(?:644|755) blob [0-9a-f]{40}\t(\.gitignore|\.gitattributes|LICENSE|[\w-]+\.md|\.github/workflows/[\w-]+\.yml|(src|tests|tools|docs)/[\w.-]+\.(uc|ini|json|xml|ps1|cs|md))$') {
        throw "Review unexpected source entry before packaging - $entry"
    }
}

$work = [IO.Directory]::CreateDirectory((Join-Path $root '.work')).FullName
if ((Get-Item -Force -LiteralPath $work).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Use a regular .work directory for isolated builds.'
}
$run = Join-Path $work ('ci-' + [guid]::NewGuid().ToString('N').Substring(0,12))
[void](New-Item -ItemType Directory -Path $run -ErrorAction Stop)
if (!$Cache) { $Cache = Join-Path $root '.tools' }
$expected = @{}
try {
    & powershell.exe -NoLogo -NoProfile -NonInteractive -File "$root/tests/Test-PushCheck.ps1" -Scratch $run
    if ($LASTEXITCODE) { throw 'Local Git hook tests failed.' }
    foreach ($pass in 1,2) {
        Write-Host "Windows build $pass of 2 from $sha"
        $copy = [IO.Directory]::CreateDirectory((Join-Path $run "$pass")).FullName
        $out = Join-Path $copy 'dist'
        & "$PSScriptRoot/Source.ps1" -Directory $out
        $zip = @(Get-ChildItem -LiteralPath $out -File -Filter '*.zip')
        if ($zip.Count -ne 1) { throw 'Expected one source archive.' }
        # Git Bash puts GNU tar first on PATH. It treats a drive letter as a remote host.
        & "$env:SystemRoot\System32\tar.exe" -xf $zip[0].FullName -C $copy --strip-components 1
        if ($LASTEXITCODE) { throw 'Cannot extract source.' }
        # Only the upstream downloads are shared. Recheck and extract them in each clean copy.
        & "$copy/tools/Setup.ps1" -Cache $Cache
        $pwsh = Join-Path $copy '.tools/pwsh/pwsh.exe'
        # Windows 11 Arm uses x64 emulation for this PowerShell and all M3 libraries.
        & $pwsh -NoProfile -NonInteractive -Command '$arch = [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture; Write-Host Mod compiler process $arch; if ($arch -ne [Runtime.InteropServices.Architecture]::X64) { exit 1 }'
        if ($LASTEXITCODE) { throw 'The pinned x64 PowerShell could not start. Check x64 support on this Windows runner.' }
        & $pwsh -NoProfile -NonInteractive -File "$copy/tests/Test.ps1"
        if ($LASTEXITCODE) { throw "Staged installer or behavior tests failed on pass $pass" }
        & $pwsh -NoProfile -NonInteractive -STA -File "$copy/tools/Deploy.ps1"
        if ($LASTEXITCODE) { throw "Deployment or archive tests failed on pass $pass" }
        & $pwsh -NoProfile -NonInteractive -File "$PSScriptRoot/Publish.ps1" -Directory $out
        if ($LASTEXITCODE) { throw "Commit or checksum verification failed on pass $pass" }
        $files = @(Get-ChildItem -LiteralPath $out -File -Force)
        if ($files.Count -ne 4) { throw 'Expected exactly two packages and two checksums.' }
        foreach ($file in $files) {
            $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            if ($pass -eq 1) { $expected[$file.Name] = $hash }
            elseif ($expected[$file.Name] -cne $hash) { throw "Builds differ for $($file.Name)" }
            else { Write-Host "PASS identical $($file.Name) $hash" }
        }
    }
    if ((git -C $root rev-parse HEAD) -cne $sha) { throw 'The checkout changed during verification.' }
    $destination = [IO.Directory]::CreateDirectory((Join-Path $root "dist/ci/$sha")).FullName
    foreach ($file in $files) {
        $target = Join-Path $destination $file.Name
        [IO.File]::Copy($file.FullName, $target, $true)
        if ((Get-FileHash -LiteralPath $target).Hash -cne $expected[$file.Name]) { throw 'Output copy mismatch.' }
    }
    Write-Host "PASS both Windows builds verified. Packages in $destination"
} finally {
    # Remove only this run's folders, never a link or a pre-existing directory.
    if ((Resolve-Path -LiteralPath $run).Path -cne $run -or (Split-Path $run) -cne $work -or
        (Split-Path $run -Leaf) -cnotmatch '^ci-[0-9a-f]{12}$' -or
        ((Get-Item -LiteralPath $run -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        (Get-ChildItem -LiteralPath $run -Force -Recurse -Attributes ReparsePoint)) {
        throw 'Unexpected temporary path. Leaving the build directory for inspection.'
    }
    Remove-Item -LiteralPath $run -Recurse -Force
}
