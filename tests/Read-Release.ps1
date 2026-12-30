# Read the bytes a player receives. Both CI and the local LE3 check use this reader.
function Read-Merge([byte[]]$bytes) {
    if ($bytes.Length -lt 15 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 4) -cne 'M3MM' -or $bytes[4] -ne 1) {
        throw 'Expected a version 1 M3M file'
    }
    $units = -[long][BitConverter]::ToInt32($bytes, 5)
    if ($units -lt 2 -or $bytes.Length -ne 13 + 2 * $units -or
        [BitConverter]::ToInt16($bytes, $bytes.Length - 6) -ne 0 -or
        [BitConverter]::ToInt32($bytes, $bytes.Length - 4) -ne 0) {
        throw 'Invalid FString length, terminator, trailing data or embedded asset count'
    }
    $encoding = [Text.UnicodeEncoding]::new($false, $false, $true)
    $encoding.GetString($bytes, 9, ($units - 1) * 2) | ConvertFrom-Json
}

function Read-ModFiles([string]$path) {
    $files = [ordered]@{}
    $path = (Resolve-Path -LiteralPath $path).Path
    if (Test-Path -LiteralPath $path -PathType Container) {
        foreach ($file in Get-ChildItem -LiteralPath $path -File -Recurse -Force) {
            $files.Add([IO.Path]::GetRelativePath($path, $file.FullName).Replace('\','/'), [IO.File]::ReadAllBytes($file.FullName))
        }
        return $files
    }
    if ([IO.Path]::GetExtension($path) -cne '.7z') { throw 'Use a staged mod folder or the 7z produced by M3.' }
    . "$PSScriptRoot/../tools/M3.ps1"
    if (!('SevenZip.SevenZipExtractor' -as [type])) { [void](Import-ManagerArchive) }
    $archive = [SevenZip.SevenZipExtractor]::new($path)
    try {
        foreach ($entry in $archive.ArchiveFileData) {
            if ($entry.IsDirectory) { continue }
            $name = $entry.FileName.Replace('\','/')
            if (($name -eq 'moddesc.ini' -or $name.EndsWith('.m3m')) -and $entry.Method -cne 'Copy') {
                throw "M3 requires uncompressed, independently readable $name"
            }
            $buffer = [IO.MemoryStream]::new()
            try {
                $archive.ExtractFile($entry.Index, $buffer)
                $files.Add($name, $buffer.ToArray())
            } finally { $buffer.Dispose() }
        }
    } finally { $archive.Dispose() }
    $files
}

function Read-Release([string]$path) {
    $files = Read-ModFiles $path
    $modes = [ordered]@{}
    $dlc = [ordered]@{}
    $descriptor = $null
    $license = $null
    foreach ($name in $files.Keys) {
        $data = $files[$name]
        if ($name -ceq 'moddesc.ini') {
            $descriptor = [Text.Encoding]::UTF8.GetString($data)
        } elseif ($name -ceq 'LICENSE.txt') {
            $license = [Text.Encoding]::UTF8.GetString($data)
        } elseif ($name -cmatch '^MergeMods/([A-Za-z]+)\.m3m$') {
            $modes[$Matches[1]] = Read-Merge $data
        } elseif ($name -cmatch '^((Hints|Restore)/Default_DLC_MOD_NoFuelGathering\.bin|DLC_MOD_NoFuelGathering/CookedPCConsole/(Mount\.dlc|Default_DLC_MOD_NoFuelGathering\.bin|DLC_MOD_NoFuelGathering_[A-Z]{3}\.tlk))$') {
            $dlc[$name] = $data
        } else {
            throw "Unexpected file $name"
        }
    }
    if (!$descriptor -or !$modes.Count -or $license -notmatch 'GPL-3.0-or-later') { throw 'Incomplete installer' }
    [pscustomobject]@{ Descriptor = $descriptor; Modes = $modes; Dlc = $dlc; Files = $files }
}
