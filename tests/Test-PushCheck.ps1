#requires -Version 5.1
# Exercise Git for Windows itself. Both repositories live inside CI's scratch directory.
param([Parameter(Mandatory)][string]$Scratch)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$project = Split-Path $PSScriptRoot
$repo = Join-Path $Scratch 'hook source'
$remote = Join-Path $Scratch 'hook remote.git'
if ((Test-Path -LiteralPath $repo) -or (Test-Path -LiteralPath $remote)) { throw 'Expected an empty test location.' }
# This script runs in its own process. Keep personal Git configuration and remote URLs out.
$env:GIT_CONFIG_GLOBAL = Join-Path $Scratch 'empty.gitconfig'
$env:GIT_CONFIG_NOSYSTEM = '1'
$env:GIT_ALLOW_PROTOCOL = 'file'
$env:GIT_TERMINAL_PROMPT = '0'
$env:NFG_TEST_LOG = Join-Path $Scratch 'tested.log'

function Invoke-FixtureGit {
    & git.exe -c user.name=Test -c user.email=test@example.invalid @args
    if ($LASTEXITCODE) { throw "Fixture Git failed: $args" }
}
Invoke-FixtureGit init --quiet --initial-branch=main $repo
Invoke-FixtureGit init --bare --quiet $remote
[void][IO.Directory]::CreateDirectory("$repo/tools")
Copy-Item -LiteralPath "$project/tools/Install-PushCheck.ps1","$project/tools/Check-Push.ps1" -Destination "$repo/tools"
[IO.File]::WriteAllText("$repo/.gitignore", ".work/`ndist/`n")
# A tiny stand-in for the expensive two-pass build records the commit that ran.
[IO.File]::WriteAllText("$repo/tools/CI.ps1", @'
param([string]$Cache)
$ErrorActionPreference = 'Stop'
if (!$Cache -or (git status --porcelain)) { throw 'Expected a clean isolated build with a cache' }
$sha = git rev-parse HEAD
Add-Content -LiteralPath $env:NFG_TEST_LOG -Value $sha
if (Test-Path -LiteralPath 'fail') { exit 17 }
$out = [IO.Directory]::CreateDirectory("$PWD/dist/ci/$sha").FullName
foreach ($name in 'No-Fuel-Gathering-LE3-0.0.1.7z','No-Fuel-Gathering-Source-0.0.1.zip') {
    [IO.File]::WriteAllText("$out/$name", $sha)
    [IO.File]::WriteAllText("$out/$name.sha256", (Get-FileHash -LiteralPath "$out/$name").Hash)
}
'@)
Invoke-FixtureGit -C $repo add .
Invoke-FixtureGit -C $repo commit --quiet -m good
$good = Invoke-FixtureGit -C $repo rev-parse HEAD
[IO.File]::WriteAllText("$repo/fail", 'test failure')
Invoke-FixtureGit -C $repo add fail
Invoke-FixtureGit -C $repo commit --quiet -m bad
$bad = Invoke-FixtureGit -C $repo rev-parse HEAD
$hook = "$repo/.git/hooks/pre-push"
[IO.File]::WriteAllText($hook, 'existing hook')
try {
    & "$repo/tools/Install-PushCheck.ps1"
    throw 'Installer accepted an existing hook'
} catch {
    if ($_.Exception.Message -notmatch 'Leaving the existing file untouched' -or [IO.File]::ReadAllText($hook) -cne 'existing hook') { throw }
}
Remove-Item -LiteralPath $hook
& "$repo/tools/Install-PushCheck.ps1"
[IO.File]::WriteAllText("$repo/tools/CI.ps1", "throw 'Working tree should be ignored'")
Invoke-FixtureGit -C $repo push --quiet $remote "${good}:refs/heads/a" "${good}:refs/heads/b"
if ((Get-Content -LiteralPath $env:NFG_TEST_LOG -Raw).Trim() -cne $good) { throw 'Expected one check of the outgoing tip' }
if (@(Get-ChildItem -LiteralPath "$repo/dist/ci/$good" -File).Count -ne 4) { throw 'Missing local outputs' }
# Git should reject the whole update when the next commit fails.
$ErrorActionPreference = 'Continue'
$failure = git.exe -C $repo push --quiet $remote 'HEAD:refs/heads/a' 2>&1
$rejected = $LASTEXITCODE -ne 0
$ErrorActionPreference = 'Stop'
if (!$rejected -or (Invoke-FixtureGit -C $remote rev-parse refs/heads/a) -cne $good) { throw "Bad push was accepted. $failure" }
Invoke-FixtureGit -C $repo push --quiet $remote ':refs/heads/b' 'HEAD:refs/tags/fixture'
if (((Get-Content -LiteralPath $env:NFG_TEST_LOG) -join ',') -cne "$good,$bad") { throw "Unexpected checks. $failure" }
if (@(Invoke-FixtureGit -C $repo worktree list).Count -ne 1) { throw 'Left a temporary checkout behind' }
& "$repo/tools/Install-PushCheck.ps1" -Uninstall
if (Test-Path -LiteralPath $hook) { throw 'Hook removal failed' }
Write-Host 'PASS pre-push isolation, duplicate tips, failure blocking, deletes, tags and safe install/removal'
