public event function ObjectVisited()
{
    local SFXGalaxyMapObject child;
    local SFXSystemLevelObject item;
    // @locals

    // @arrival

    // Rebuild the game's scan markers after the visit flags are up to date.
    m_nScannedPlanets = 0;
    foreach Children(child)
    {
        item = SFXSystemLevelObject(child);
        if (item == None || !item.HasBeenSystemScanned())
        {
            continue;
        }
        ++m_nScannedPlanets;
        if (item.CanBeSystemScanned())
        {
            item.SpawnSystemScanMarker(false);
        }
    }
    m_bSystemReapersActive = false;
    Super.ObjectVisited();
}
