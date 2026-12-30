#requires -Version 7.6
# Run from the project's portable PowerShell. M3 contains its own editor library,
# so load it in a different process from the Legendary Explorer build tools.
function Get-ManagerLibraries {
    $tools = Join-Path $PSScriptRoot '../.tools'
    $manager = Join-Path $tools 'ME3TweaksModManager/ME3TweaksModManager.exe'
    $libs = Join-Path $tools 'm3-libs-9.2.2.138'
    $digest = '90a65772534c29bbabd2c7bd983bcd86dcbe9b20cffcedb6cb226075910ab560'
    if (!(Test-Path -LiteralPath $manager) -or (Get-FileHash -LiteralPath $manager).Hash -ne $digest) {
        throw 'Run tools/Setup.ps1 to obtain the pinned ME3Tweaks Mod Manager 9.2.2.138.'
    }

    # Read the published .NET single-file v6 manifest. Only use flat DLL entries
    # from this exact build. PowerShell already supplies the desktop runtime.
    [void][IO.Directory]::CreateDirectory($libs)
    $reader = [IO.BinaryReader]::new([IO.File]::OpenRead($manager))
    try {
        $file = $reader.BaseStream
        $encoding = [Text.Encoding]::Latin1
        $marker = [Convert]::FromHexString('8b1202b96a612038727b930214d7a03213f5b9e6efae3318ee3b2dce24b36aae')
        $header = $encoding.GetString($reader.ReadBytes(16MB))
        $offset = $header.IndexOf($encoding.GetString($marker), [StringComparison]::Ordinal)
        if ($offset -lt 8) { throw 'Missing .NET bundle header' }
        $file.Position = $offset - 8
        $file.Position = $reader.ReadInt64()
        if ($reader.ReadUInt32() -ne 6 -or $reader.ReadUInt32() -ne 0) { throw 'Unexpected .NET manifest version' }
        $count = $reader.ReadInt32()
        [void]$reader.ReadString() # Bundle ID
        $file.Position += 40 # Location of deps.json, runtimeconfig.json and flags
        for ($i = 0; $i -lt $count; ++$i) {
            $start = $reader.ReadInt64()
            $size = $reader.ReadInt64()
            $compressed = $reader.ReadInt64()
            $kind = $reader.ReadByte()
            $name = $reader.ReadString()
            if ($kind -notin 1,2 -or $name -notmatch '^[a-z0-9._-]+\.dll$' -or
                (Test-Path -LiteralPath (Join-Path $PSHOME $name))) { continue }
            if ($compressed) { throw "Unexpected compressed library $name" }
            $resume = $file.Position
            $file.Position = $start
            $bytes = $reader.ReadBytes($size)
            $file.Position = $resume
            $dest = Join-Path $libs $name
            if (!(Test-Path -LiteralPath $dest) -or
                (Get-FileHash -LiteralPath $dest).Hash -ne [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))) {
                [IO.File]::WriteAllBytes($dest, $bytes)
            }
        }
    } finally {
        $reader.Dispose()
    }
    $libs
}

function Import-ManagerArchive {
    $libs = Get-ManagerLibraries
    [void][Reflection.Assembly]::LoadFrom("$libs/SevenZipSharp.dll")
    [SevenZip.SevenZipBase]::SetLibraryPath("$libs/7z64.dll")
    $libs
}

function Import-ModManager {
    $libs = Import-ManagerArchive
    foreach ($library in 'ME3TweaksModManager','ME3TweaksCore','ME3TweaksCoreWPF','LegendaryExplorerCore','AdonisUI') {
        [void][Reflection.Assembly]::LoadFrom("$libs/$library.dll")
    }
    # M3 validators get their messages and status colours from WPF resources.
    Add-Type -AssemblyName PresentationFramework
    [Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
    $app = [Windows.Application]::new()
    $app.ShutdownMode = 'OnExplicitShutdown'
    foreach ($resource in '/ME3TweaksModManager;component/modmanager/localizations/int.xaml','/AdonisUI;component/ColorSchemes/Light.xaml') {
        $app.Resources.MergedDictionaries.Add([Windows.Application]::LoadComponent([uri]::new($resource, [UriKind]::Relative)))
    }
}
