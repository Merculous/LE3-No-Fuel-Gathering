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

function Read-Release([string]$path) {
    $zip = [IO.Compression.ZipFile]::OpenRead($path)
    $modes = [ordered]@{}
    $dlc = [ordered]@{}
    $descriptor = $null
    $license = $null
    try {
        foreach ($entry in $zip.Entries) {
            $buffer = [IO.MemoryStream]::new()
            $stream = $entry.Open()
            try {
                $stream.CopyTo($buffer)
                $data = $buffer.ToArray()
            } finally {
                $stream.Dispose()
                $buffer.Dispose()
            }
            if ($entry.FullName -ceq 'moddesc.ini' -and $null -eq $descriptor) {
                $descriptor = [Text.Encoding]::UTF8.GetString($data)
            } elseif ($entry.FullName -ceq 'LICENSE.txt' -and $null -eq $license) {
                $license = [Text.Encoding]::UTF8.GetString($data)
            } elseif ($entry.FullName -cmatch '^MergeMods/([A-Za-z]+)\.m3m$' -and !$modes.Contains($Matches[1])) {
                $modes[$Matches[1]] = Read-Merge $data
            } elseif ($entry.FullName -cmatch '^((Hints|Restore)/Default_DLC_MOD_NoFuelGathering\.bin|DLC_MOD_NoFuelGathering/CookedPCConsole/(Mount\.dlc|Default_DLC_MOD_NoFuelGathering\.bin|DLC_MOD_NoFuelGathering_[A-Z]{3}\.tlk))$' -and !$dlc.Contains($entry.FullName)) {
                $dlc[$entry.FullName] = $data
            } else {
                throw "Unexpected or duplicate ZIP entry $($entry.FullName)"
            }
        }
    } finally {
        $zip.Dispose()
    }
    if (!$descriptor -or !$modes.Count -or $license -notmatch 'GPL-3.0-or-later') { throw 'Incomplete installer' }
    [pscustomobject]@{ Descriptor = $descriptor; Modes = $modes; Dlc = $dlc }
}
