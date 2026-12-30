#requires -Version 5.1
# No Fuel Gathering pre-push check. Installed in .git/hooks by Install-PushCheck.ps1.
# Git supplies one line per updated ref. Test each distinct branch tip once.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$tips = [Collections.Generic.HashSet[string]]::new()
while ($null -ne ($line = [Console]::In.ReadLine())) {
    if ($line -cnotmatch '^\S+ ([0-9a-f]{40}) (\S+) [0-9a-f]{40}$') { throw 'Invalid pre-push input from Git.' }
    if ($Matches[2] -clike 'refs/heads/*' -and $Matches[1] -ne ('0' * 40)) {
        [void]$tips.Add($Matches[1])
    }
}
if (!$tips.Count) { return }

# Do not pass the pushing checkout's index or Git directory to the clean checkout.
$top = git rev-parse --show-toplevel
if ($LASTEXITCODE) { throw 'Cannot locate the Git checkout.' }
$root = (Resolve-Path -LiteralPath $top).Path
$localVars = git rev-parse --local-env-vars
if ($LASTEXITCODE) { throw 'Cannot identify Git environment variables.' }
foreach ($key in $localVars) { [Environment]::SetEnvironmentVariable($key, $null, 'Process') }
$work = [IO.Directory]::CreateDirectory((Join-Path $root '.work')).FullName
if ((Get-Item -LiteralPath $work -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Expected a regular .work directory.'
}

foreach ($sha in $tips) {
    Write-Host "Testing outgoing commit $sha on Windows"
    $tree = Join-Path $work ('push-' + [guid]::NewGuid().ToString('N').Substring(0,12))
    git -C $root worktree add --quiet --detach $tree $sha
    if ($LASTEXITCODE) { throw "Cannot check out outgoing commit $sha" }
    try {
        Push-Location -LiteralPath $tree
        try {
            $ci = Join-Path $tree 'tools/CI.ps1'
            if (!(Test-Path -LiteralPath $ci -PathType Leaf)) { throw "No tools/CI.ps1 at $sha" }
            # Older checkouts run their original CI with an isolated download cache.
            $options = @()
            if ((Get-Command -Name $ci -CommandType ExternalScript).Parameters.ContainsKey('Cache')) {
                $options = @('-Cache', (Join-Path $root '.tools'))
            }
            & powershell.exe -NoProfile -NonInteractive -File $ci @options
            if ($LASTEXITCODE) { throw "Push stopped. Windows CI failed for $sha" }
        } finally { Pop-Location }

        $files = @(Get-ChildItem -LiteralPath "$tree/dist/ci/$sha" -File -Force)
        if ($files.Count -ne 4) { throw 'CI must produce both packages and both checksums.' }
        $out = [IO.Directory]::CreateDirectory((Join-Path $root "dist/ci/$sha")).FullName
        foreach ($file in $files) {
            if ($file.Name -cnotmatch '^No-Fuel-Gathering-(LE3|Source)-\d+\.\d+\.\d+\.(7z|zip)(\.sha256)?$') {
                throw "Unexpected CI output $($file.Name)"
            }
            $dest = Join-Path $out $file.Name
            [IO.File]::Copy($file.FullName, $dest, $true)
            if ((Get-FileHash -LiteralPath $file.FullName).Hash -cne (Get-FileHash -LiteralPath $dest).Hash) {
                throw "Failed copying $($file.Name)"
            }
        }
        Write-Host "PASS local Windows checks for $sha. Packages in $out"
    } finally {
        # Only remove the detached checkout created above. Git refuses a dirty worktree.
        if ((Resolve-Path -LiteralPath $tree).Path -cne $tree -or (Split-Path $tree) -cne $work -or
            (Split-Path $tree -Leaf) -cnotmatch '^push-[0-9a-f]{12}$' -or
            ((Get-Item -LiteralPath $tree -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            (Get-ChildItem -LiteralPath $tree -Force -Recurse -Attributes ReparsePoint)) {
            throw 'Unexpected temporary checkout. Leaving it for inspection.'
        }
        git -C $root worktree remove $tree
        if ($LASTEXITCODE) { throw "Could not remove temporary checkout $tree" }
    }
}
