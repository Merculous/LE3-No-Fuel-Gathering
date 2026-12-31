#requires -Version 7.4
# Verify locally by default. Only the trusted main job gets a write token.
[CmdletBinding()]
param([switch]$Publish, [string]$Directory = (Join-Path $PSScriptRoot '../dist'))
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot
$repo = 'Merculous/LE3-No-Fuel-Gathering'
$sha = git -C $root rev-parse HEAD
if ($sha -cnotmatch '^[0-9a-f]{40}$') { throw 'Expected a full Git commit SHA' }
$short = $sha.Substring(0, 10)
$descriptor = Get-Content -LiteralPath "$root/src/moddesc.template.ini" -Raw
if ($descriptor -notmatch '(?m)^modver = (\d+\.\d+\.\d+)\r?$') { throw 'Missing mod version' }
$version = $Matches[1]
$source = "No-Fuel-Gathering-Source-$version.zip"
$player = "No-Fuel-Gathering-LE3-$version.7z"
$files = [ordered]@{}
foreach ($name in $player, $source) {
    $path = (Resolve-Path -LiteralPath (Join-Path $Directory $name)).Path
    $hash = (Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
    if ([IO.File]::ReadAllText("$path.sha256").TrimEnd() -cne "$hash  $name") { throw "Checksum mismatch for $name" }
    $files[$name] = $path
    $files["$name.sha256"] = "$path.sha256"
}
$zip = [IO.Compression.ZipFile]::OpenRead($files[$source])
try {
    if ($zip.Comment -cne $sha) { throw 'Git archive does not match the checkout' }
} finally { $zip.Dispose() }
Write-Host "Verified $version packages and source commit $sha"
if (!$Publish) { return }

if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:RUNNER_OS -cne 'Windows' -or $env:GITHUB_JOB -cne 'preview' -or $env:GITHUB_REPOSITORY -cne $repo -or
    $env:GITHUB_EVENT_NAME -cne 'push' -or $env:GITHUB_REF -cne 'refs/heads/main' -or $env:GITHUB_SHA -cne $sha) {
    throw 'Only the hosted Windows preview job for a main push may publish'
}
function Test-CurrentHead {
    $headSha = gh api "repos/$repo/commits/main" --jq .sha
    if ($headSha -cne $sha) { Write-Host "Superseded by $headSha. Skipping preview."; return $false }
    return $true
}
if (!(Test-CurrentHead)) { return }

# Stage unique filenames so an upload failure cannot remove the current downloads.
$stage = [IO.Directory]::CreateDirectory((Join-Path $root ".work/preview-$short")).FullName
$assets = [ordered]@{}
foreach ($name in $player, $source) {
    $newName = $name.Replace("-$version.", "-$version-$short.")
    $dest = Join-Path $stage $newName
    [IO.File]::Copy($files[$name], $dest, $true)
    $hash = (Get-FileHash -LiteralPath $dest).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText("$dest.sha256", "$hash  $newName" + [char]10)
    $assets[$newName] = $dest
    $assets["$newName.sha256"] = "$dest.sha256"
}
$title = "No Fuel Gathering $version - Preview ($short)"
$url = "https://github.com/$repo"
$notes = @"
<!-- no-fuel-gathering-preview -->
**[Download the LE3 installer]($url/releases/download/preview/No-Fuel-Gathering-LE3-$version-$short.7z)** · [View on Nexus Mods](https://www.nexusmods.com/masseffectlegendaryedition/mods/3720)

By [Merculous](https://github.com/Merculous). GPT 6.3 Astra helped write the code.

Drag the intact 7z into [ME3Tweaks Mod Manager](https://me3tweaks.com/modmanager/) 9.0 or later. Choose a mode before opening the galaxy map. Manual and Reveal require the [LE3 Community Patch](https://www.nexusmods.com/masseffectlegendaryedition/mods/13).

If 0.1.2 reported an NFG_FuelMode error at line 53, import this update and reapply your preferred mode.

**Make a separate save first.** The default marks available fuel wrecks collected without adding fuel. Changing modes or uninstalling cannot undo saved visits.

With a save loaded, go to **Pause → Options → Mod controlled game settings** to change the mode or switch off fuel notifications. Save after the first welcome to keep it dismissed.

This rolling test build passed offline checks. Live testing is still in progress. [Instructions]($url/blob/$sha/README.md) · [Source for $short]($url/tree/$sha) · [Report a problem]($url/issues)

The matching GPL source ZIP and SHA-256 checksums are attached below.
"@
$notesPath = Join-Path $stage 'notes.md'
[IO.File]::WriteAllText($notesPath, $notes)
$results = gh api "repos/$repo/releases?per_page=100" | ConvertFrom-Json
$prior = @($results | Where-Object tag_name -CEQ 'preview')
$upload = @($assets.Values)
if (!$prior.Count) {
    $tags = gh api "repos/$repo/git/matching-refs/tags/preview" | ConvertFrom-Json
    if ($tags | Where-Object ref -CEQ 'refs/tags/preview') { throw 'Unmanaged preview tag already exists' }
    gh release create preview @upload --repo $repo --target $sha --prerelease --latest=false --title $title --notes-file $notesPath
} else {
    $old = $prior[0]
    if (!$old.prerelease -or $old.draft -or $old.immutable -or $old.body -notlike '*<!-- no-fuel-gathering-preview -->*') {
        throw 'Refusing to replace a release outside the rolling preview workflow'
    }
    $tag = gh api "repos/$repo/git/ref/tags/preview" --jq .object.sha
    if ($tag -ceq $sha -and $old.name -ceq $title -and
        @($old.assets | Where-Object { $assets.Contains($_.name) -and $_.state -eq 'uploaded' }).Count -eq 4) {
        foreach ($name in $assets.Keys) {
            $remote = $old.assets | Where-Object name -CEQ $name
            $hash = (Get-FileHash -LiteralPath $assets[$name]).Hash.ToLowerInvariant()
            if ($remote.digest -cne "sha256:$hash") { throw "Published files differ for the same commit - $name" }
        }
        Write-Host "Already published $sha"
        return
    }
    # Only the incoming commit's files can be replaced on retry.
    gh release upload preview @upload --repo $repo --clobber
    if (!(Test-CurrentHead)) { return }
    if ($tag -cne $sha) {
        gh api --method PATCH "repos/$repo/git/refs/tags/preview" -f "sha=$sha" -F force=false --silent
    }
    gh release edit preview --repo $repo --target $sha --prerelease --latest=false --title $title --notes-file $notesPath
}
$current = gh api "repos/$repo/releases/tags/preview" | ConvertFrom-Json
if (!$current.prerelease -or $current.draft -or $current.name -cne $title -or
    (gh api "repos/$repo/git/ref/tags/preview" --jq .object.sha) -cne $sha) { throw 'Wrong release or tag' }
foreach ($name in $assets.Keys) {
    $asset = @($current.assets | Where-Object name -CEQ $name)
    $hash = (Get-FileHash -LiteralPath $assets[$name]).Hash.ToLowerInvariant()
    if ($asset.Count -ne 1 -or $asset[0].state -ne 'uploaded' -or $asset[0].digest -cne "sha256:$hash") {
        throw "Upload verification failed for $name"
    }
}
# Retire only previously generated preview assets after all new files verify.
foreach ($asset in $current.assets) {
    if (!$assets.Contains($asset.name) -and $asset.name -cmatch '^No-Fuel-Gathering-(LE3|Source)-\d+\.\d+\.\d+-[a-f0-9]{10}\.(7z|zip)(\.sha256)?$') {
        gh api --method DELETE "repos/$repo/releases/assets/$($asset.id)" --silent
    }
}
Write-Host "Verified all release assets at $($current.html_url)"
