// Two independent sliders share this template. M3 embeds the generated source.
class @CLASS@ extends SFXGUI_OptionsObject within BioSFHandler_Options;

var int Selection;
var bool Loaded;
var bool Edited;

private function int ReadChoice()
{
    local BioWorldInfo World;
    World = BioWorldInfo(Class'Engine'.static.GetCurrentWorldInfo());
    if (World == None || World.GetGlobalVariables() == None)
    {
        return 0;
    }
    return World.GetGlobalVariables().GetInt(54874);
}

public event function bool OptionIsAvailable()
{
    local BioWorldInfo World;
    World = BioWorldInfo(Class'Engine'.static.GetCurrentWorldInfo());
    if (int(Outer.GuiMode) != 0 || World == None || World.GetGlobalVariables() == None)
    {
        return false;
    }
    return true;
}

public event function int GetOptionValue()
{
    local int Saved;
    if (!Loaded)
    {
        Saved = ReadChoice();
        if (@HINT@)
        {
            Selection = int(Saved >= 10);
        }
        else
        {
            if (Saved >= 10)
            {
                Saved -= 10;
            }
            Selection = Clamp(Saved, 0, 5);
        }
        Loaded = true;
    }
    return Selection;
}

public event function ConstructTextSliderOption(out BioSFHandler_Options.TextSliderOption Option)
{
    local BioSFHandler_Options.OptionText Entry;
    local int i;
    local int MaxIndex;

    Option.Values.Length = 0;
    MaxIndex = 5;
    if (@HINT@)
    {
        MaxIndex = 1;
    }
    for (i = 0; i <= MaxIndex; ++i)
    {
        Entry.Value = i;
        Entry.Story = Option.Story;
        if (@HINT@)
        {
            Entry.Label = stringref(73819398 + i);
        }
        else
        {
            Entry.Label = stringref(73819400 + i);
        }
        Option.Values.AddItem(Entry);
    }
    Option.DefaultVal = GetOptionValue();
}

public event function ApplyOptionValue(int nValue)
{
    if (nValue < 0 || nValue > 5 || (@HINT@ && nValue > 1))
    {
        return;
    }
    if (GetOptionValue() != nValue)
    {
        Selection = nValue;
        Edited = true;
    }
}

public event function ResetToDefault()
{
    ApplyOptionValue(0);
}

public event function SaveOption()
{
    local BioWorldInfo World;
    local int Saved;
    if (!Edited || !OptionIsAvailable())
    {
        return;
    }
    World = BioWorldInfo(Class'Engine'.static.GetCurrentWorldInfo());
    Saved = Selection;
    if (@HINT@)
    {
        Saved = ReadChoice();
        if (Saved >= 10)
        {
            Saved -= 10;
        }
        if (Selection == 1)
        {
            Saved += 10;
        }
    }
    else if (ReadChoice() >= 10)
    {
        // Preserve the notification switch when changing collection modes.
        Saved += 10;
    }
    World.GetGlobalVariables().SetInt(54874, Saved, true);
    Edited = false;
}

defaultproperties
{
}
