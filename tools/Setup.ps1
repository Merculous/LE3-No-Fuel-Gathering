#requires -Version 5.1
# Install project-local build tools from pinned upstream releases. No PATH changes.
[CmdletBinding()]
param([string]$Cache)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$tools = Join-Path (Split-Path $PSScriptRoot) '.tools'
[void][IO.Directory]::CreateDirectory($tools)

if (!$Cache) { $Cache = $tools }
[void][IO.Directory]::CreateDirectory($Cache)

function Install-Archive([string]$url, [string]$digest, [string]$folder, [string]$file) {
    $archive = Join-Path $Cache $file
    $destination = Join-Path $tools $folder
    if (!(Test-Path -LiteralPath $archive)) {
        Write-Host "Downloading $file"
        Invoke-WebRequest -Uri $url -UseBasicParsing -OutFile $archive
    }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $digest) {
        throw "Checksum mismatch. Inspect $archive and remove the bad copy before retrying."
    }
    [void][IO.Directory]::CreateDirectory($destination)
    # Windows tar supports both the self-extracting 7z and Windows drive paths.
    & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $destination
    if ($LASTEXITCODE -ne 0) { throw "Could not extract $archive with Windows tar.exe." }
}

Install-Archive 'https://github.com/ME3Tweaks/LegendaryExplorer/releases/download/6.6.0.6689/LegendaryExplorer_6.6.0.6689.7z' `
    '150e862764f0d86ef69ca77646d2e1f4ba30e0441d2f71e1bb8c392e96c20b0e' 'lex' 'lex.7z'
Install-Archive 'https://github.com/PowerShell/PowerShell/releases/download/v7.7.1/PowerShell-7.7.1-win-x64.zip' `
    '8f4c3878c8da9a5a599c23294fd585ab3c4269a4ec140cf18b7904cdca132a48' 'pwsh' 'pwsh.zip'
# The official self-extractor is an archive. Read it with tar without running it.
Install-Archive 'https://github.com/ME3Tweaks/ME3TweaksModManager/releases/download/9.2.2.138/ME3TweaksModManagerExtractor_9.2.2.138.exe' `
    '358091eb5370c5ac1cdca02b256ae23357aab9542ab9aa57331e8e778d56d631' '.' 'm3-extractor.exe'
Write-Host 'Verified and extracted portable ME3Tweaks Mod Manager, Legendary Explorer and PowerShell in .tools'
