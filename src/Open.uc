    // 1 clears every available wreck. 4 only reveals them.
    if (view >= 3 && view <= 5)
    {
        here = oGalaxyCam.m_pCurrentSystem;
    }
    // A first open in any active mode needs counts across the unlocked map.
    if (mode >= 1 && mode <= 5 && oGalaxyCam.m_pGalaxyMap != None)
    {
        welcoming = !world.GetGlobalVariables().GetBool(54875);
    }
    if ((welcoming || mode == 1 || mode == 4) && oGalaxyCam.m_pGalaxyMap != None)
    {
        foreach oGalaxyCam.m_pGalaxyMap.Clusters(region)
        {
            if (region != None && region.IsVisible() && region.IsUsable())
            {
                foreach region.Systems(target)
                {
                    if (target != None)
                    {
                        targets.AddItem(target);
                    }
                }
            }
        }
    }
    else if (mode == 3 && here != None)
    {
        targets.AddItem(here);
    }
