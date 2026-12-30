    local BioCameraBehaviorGalaxy camera;
    local BioSFHandler_GalaxyMap panel;

    // OnStart clears m_bInitialized before restoring the initial view.
    // Initialize handles that view. Here we only handle subsequent arrivals.
    if (mode == 2 || mode == 3 || hints)
    {
        camera = GetGalaxyBehavior();
        if (camera != None)
        {
            panel = camera.GetGUI();
        }
        if (panel != None && panel.m_bInitialized)
        {
            here = Self;
            if (mode == 2 || mode == 3)
            {
                targets.AddItem(here);
            }
        }
    }
