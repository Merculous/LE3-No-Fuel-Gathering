    // The welcome already contains the count on first open.
    if (!welcoming && choice < 10 && gatheredCount > 0)
    {
        player = world.GetLocalPlayerController();
        if (player != None && player.HintSystem != None)
        {
            player.HintSystem.AddNotification_Custom(4.0, "Fuel gathering",
                "Fuel wrecks marked as gathered: " $ gatheredCount,
                "", "", 'None', 'None', 'None', 0, 0, -1, 'None', true);
        }
    }
