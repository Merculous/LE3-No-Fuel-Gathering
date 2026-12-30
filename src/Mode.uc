    // The installer is the fallback for a fresh save. Adding 10 mutes counts and hints.
    world = BioWorldInfo(Class'Engine'.static.GetCurrentWorldInfo());
    if (world != None && world.GetGlobalVariables() != None)
    {
        choice = world.GetGlobalVariables().GetInt(54874);
        mode = choice;
        if (choice >= 10 && choice <= 15)
        {
            mode = choice - 10;
        }
        if (mode == 0)
        {
            mode = @DEFAULT@;
        }
        hints = choice < 10 && (mode == 4 || mode == 5);
    }
