    local BioPlayerController player;
    local SFXSystem neighbor;
    local BioPlanet wreck;
    local bool unclaimed;
    local int systemLeft;
    local int systemTotal;
    local int clusterLeft;
    local int clusterTotal;

    if (hints && here != None@IN_SYSTEM@)
    {
        region = SFXCluster(here.Outer);
        player = world.GetLocalPlayerController();
        if (region != None && region.IsVisible() && region.IsUsable() && player != None && player.HintSystem != None)
        {
            // Only the current cluster is needed for counts. No cross-trip cache.
            foreach region.Systems(neighbor)
            {
                if (neighbor == None || !neighbor.IsVisible() || !neighbor.IsUsable())
                {
                    continue;
                }
                foreach neighbor.Planets(wreck)
                {
                    if (wreck == None || (wreck.Class.Name != 'SFXGalaxyMapDestroyedFuelDepot'
                                       && wreck.Class.Name != 'SFXGalaxyMapFuelDepotDestroyable'))
                    {
                        continue;
                    }
                    if (!wreck.IsVisible() || !wreck.IsUsable())
                    {
                        continue;
                    }
                    unclaimed = !wreck.IsVisited();
                    if (unclaimed && !wreck.CanBeSystemScanned())
                    {
                        continue;
                    }
                    ++clusterTotal;
                    if (unclaimed)
                    {
                        ++clusterLeft;
                    }
                    if (neighbor == here)
                    {
                        ++systemTotal;
                        if (unclaimed)
                        {
                            ++systemLeft;
                        }
                    }
                }
            }
            if (clusterLeft > 0 && welcoming)
            {
                welcomeCounts = "    System " $ systemLeft $ "/" $ systemTotal $ "    Cluster " $ clusterLeft $ "/" $ clusterTotal;
            }
            else if (clusterLeft > 0)
            {
                player.HintSystem.AddNotification_Custom(4.0, "Fuel wrecks available",
                    "System " $ systemLeft $ "/" $ systemTotal $ "    Cluster " $ clusterLeft $ "/" $ clusterTotal,
                    "", "", 'None', 'None', 'None', 0, 0, -1, 'None', true);
            }
        }
    }
