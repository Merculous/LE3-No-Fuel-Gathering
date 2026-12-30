    local string welcomeBody;

    if (welcoming)
    {
        player = world.GetLocalPlayerController();
        if (player != None && player.HintSystem != None)
        {
            welcomeBody = "Found " $ remainingCount $ "/" $ unlockedCount $ " fuel resources to gather. ";
            if (mode == 1)
            {
                welcomeBody = welcomeBody $ "Gathered " $ gatheredCount $ " for you!";
            }
            else if (mode == 2)
            {
                welcomeBody = welcomeBody $ "I will gather them when you travel!";
            }
            else if (mode == 3)
            {
                welcomeBody = welcomeBody $ "Gathered " $ gatheredCount $ " in this system for you!";
            }
            else if (mode == 4)
            {
                welcomeBody = welcomeBody $ "Revealed " $ revealedCount $ " new markers for manual pickup!";
            }
            else
            {
                welcomeBody = welcomeBody $ "Scan and pick them up yourself!";
            }
            welcomeBody = welcomeBody $ " Have fun exploring!" $ welcomeCounts;
            player.HintSystem.AddNotification_Custom(12.0, "Thank you for installing this mod!", "I hope you enjoy!",
                welcomeBody, "", 'None', 'None', 'None', 0, 0, -1, 'None', false);
            world.GetGlobalVariables().SetBool(54875, true, false, true);
        }
    }
