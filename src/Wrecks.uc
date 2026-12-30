    foreach targets(target)
    {
        if (target == None || !target.IsVisible() || !target.IsUsable())
        {
            continue;
        }
        region = SFXCluster(target.Outer);
        if (region == None || !region.IsVisible() || !region.IsUsable())
        {
            continue;
        }
        foreach target.Planets(site)
        {
            // Match the exact gameplay classes. A name containing "fuel" may be a war asset.
            if (site == None || (site.Class.Name != 'SFXGalaxyMapDestroyedFuelDepot'
                              && site.Class.Name != 'SFXGalaxyMapFuelDepotDestroyable'))
            {
                continue;
            }
            // EGM uses the same class for intact and destroyed stations.
            if (!site.IsVisible() || !site.IsUsable())
            {
                continue;
            }
            if (site.IsVisited())
            {
                if (welcoming)
                {
                    ++unlockedCount;
                }
                continue;
            }
            if (!site.CanBeSystemScanned())
            {
                continue;
            }
            if (welcoming)
            {
                ++unlockedCount;
                ++remainingCount;
                // The extra systems are read only for the first welcome count.
                if (mode == 2 || mode == 5 || (mode == 3 && target != here))
                {
                    continue;
                }
            }
            if (!site.HasBeenSystemScanned())
            {
                site.SetSystemScannedState(true);
                if (welcoming && mode == 4 && site.HasBeenSystemScanned())
                {
                    ++revealedCount;
                }
            }
            if (mode != 4)
            {
                // Calling the wreck's ObjectVisited would award fuel.
                site.SetVisited(true);
                if (site.IsVisited())
                {
                    ++gatheredCount;
                }
                if (site.ScanEmitter != None)
                {
                    site.RemoveSystemScanMarker();
                }
            }
            // @marker
        }
    }
