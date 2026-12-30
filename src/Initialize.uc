public final event function Initialize()
{
    local int view;
    local float alert;
    // @locals

    m_bInitialized = true;
    oGalaxyCam.m_bPaused = false;
    bForceControlUpdate = true;
    view = oGalaxyCam.m_nCurrentState;

    // @open

    // Preserve the map's camera, controls and title on all five views.
    if (view == 4)
    {
        if (oGalaxyCam.m_pCameraObject != None)
        {
            oGalaxyCam.m_vLastCameraLocation = oGalaxyCam.m_pCameraObject.Location;
        }
        oGalaxyCam.m_bRefreshPlanetUsable = true;
    }
    if (view == 3 && oGalaxyCam.m_pCurrentSystem != None)
    {
        alert = oGalaxyCam.m_pCurrentSystem.m_fReaperAlertLevel;
    }
    if (view == 1 || view == 3)
    {
        SetTitleStrings(TextGalaxyTitle, 0);
    }
    AS_SetReaperAlert(alert);
    if (view == 2 || view == 3)
    {
        oGalaxyCam.UpdateFuelAndCashDisplay();
    }
    else
    {
        AS_UpdateFuelRemaining("", "");
    }
    oGalaxyCam.UpdateUITitle();
    oGalaxyCam.m_bRebuildPlanetRingCache = true;
    oGalaxyCam.BuildSelectors();
    oGalaxyCam.UpdateSelectorPositions();
}
