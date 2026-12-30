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

function ConvertTo-TestSlider([string]$code) {
    $code = $code -creplace 'class (\w+) extends SFXGUI_OptionsObject within BioSFHandler_Options;', 'public class $1 : SliderBase {'
    $code = $code -creplace '(?s)defaultproperties.*$', '}'
    $code = $code.Replace('var ', 'private ').Replace('private function ', 'private ').Replace('public event function ', 'public ')
    $code = $code -creplace 'public (ApplyOptionValue|ConstructTextSliderOption|ResetToDefault|SaveOption)\(', 'public void $1('
    $code = $code.Replace('out TextSliderOption ', 'BioSFHandler_Options.TextSliderOption ').Replace('Option.Values.Length = 0;', 'Option.Values.Clear();')
    $code = $code.Replace('int(Outer.GuiMode)', 'Outer.GuiMode').Replace('int(Saved >= 10)', '(Saved >= 10 ? 1 : 0)')
    $code = $code.Replace('stringref(', '(').Replace('local OptionText Entry;', 'BioSFHandler_Options.OptionText Entry = default;')
    ConvertTo-TestFunction $code
}

function Test-Behavior($release) {
    $mock = Get-Content -LiteralPath "$PSScriptRoot/Mock.cs" -Raw
    $sources = foreach ($mode in $release.Modes.Keys) {
        $changes = $release.Modes[$mode].files[0].changes
        $open = ConvertTo-TestFunction $changes[0].scriptupdate.scripttext
        $arrival = ConvertTo-TestFunction $changes[1].scriptupdate.scripttext
        $body = $mock.Replace('@MODE@', $mode).Replace('// @open', $open).Replace('// @arrival', $arrival)
        if ($mode -ne 'Restore') {
            $sliders = foreach ($change in $changes[2..3]) { ConvertTo-TestSlider $change.classupdate.scripttext }
            $checks = Get-Content "$PSScriptRoot/SliderCases.cs" -Raw
            $body = $body.Replace('// @sliders', ($sliders -join [Environment]::NewLine)).Replace('// @sliderTests', $checks)
        }
        $body
    }
    Add-Type -TypeDefinition ($sources -join "`n") -CompilerOptions '/nowarn:0219,0162'
    foreach ($mode in $release.Modes.Keys) {
        $cases = "NFG_$mode.Cases" -as [type]
        $cases::Run()
        Write-Host "PASS $mode - simulated settings, welcome, map opens, travel, unlocks and hints"
    }
}
