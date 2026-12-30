# Execute the packaged function bodies against small, synthetic map objects.
# Translate only syntax used by these scripts. C# compilation rejects unknown APIs.
function ConvertTo-TestFunction([string]$code) {
    $code = $code -replace '//[^\n]*', ''
    $code = $code.Replace('public final event function', 'public void').Replace('public event function', 'public override void')
    $code = $code.Replace("BioWorldInfo(Class'Engine'.static.GetCurrentWorldInfo())", 'BioWorldInfo.Current')
    $code = $code -creplace '(SFXCluster|SFXSystemLevelObject)\(([\w.]+)\)', '($2 as $1)'
    $code = $code -creplace 'local array<(\w+)> (\w+);', 'List<$1> $2 = new List<$1>();'
    $code = $code -creplace 'local name (\w+);', 'string $1 = null;'
    $code = $code -creplace 'local (\w+) (\w+);', '$1 $2 = default;'
    $code = $code -creplace 'foreach ([\w.]+)\((\w+)\)\s*\{', 'foreach (var _$2 in $1) { $2 = _$2;'
    $code = $code -creplace "'(\w+)'", '"$1"'
    $code = $code -creplace '\bNone\b', 'null'
    $code = $code -creplace '\bSelf\b', 'this'
    $code.Replace('Super.', 'base.').Replace('.AddItem(', '.Add(').Replace(' $ ', ' + ')
}

function Test-Behavior($release) {
    $mock = Get-Content -LiteralPath "$PSScriptRoot/Mock.cs" -Raw
    $sources = foreach ($mode in $release.Modes.Keys) {
        $changes = $release.Modes[$mode].files[0].changes
        $open = ConvertTo-TestFunction $changes[0].scriptupdate.scripttext
        $arrival = ConvertTo-TestFunction $changes[1].scriptupdate.scripttext
        $mock.Replace('@MODE@', $mode).Replace('// @open', $open).Replace('// @arrival', $arrival)
    }
    Add-Type -TypeDefinition ($sources -join "`n") -CompilerOptions '/nowarn:0219'
    foreach ($mode in $release.Modes.Keys) {
        $cases = "NFG_$mode.Cases" -as [type]
        $cases::Run()
        Write-Host "PASS $mode - simulated map open, travel, return, visibility, unlocks and hints"
    }
}
