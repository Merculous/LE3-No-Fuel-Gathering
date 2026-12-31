# No Fuel Gathering

**[View on Nexus Mods](https://www.nexusmods.com/masseffectlegendaryedition/mods/3720)** · [GitHub prerelease](https://github.com/Merculous/LE3-No-Fuel-Gathering/releases/tag/preview) · [Testing checklist](docs/Testing.md) · [Developer guide](docs/Development.md)

**Is that last 50% a war asset, or is it just fuel?**

**No Fuel Gathering** lets you skip the hunt for fuel wrecks in Mass Effect 3 Legendary Edition. By default, opening the galaxy map marks every available fuel wreck as collected. If fuel was the last thing you needed in a system, that can take you straight to 100%.

**Automatic collection gives you no fuel.** You still pay for fuel at depots and burn it during travel. War assets, credits, quest items and other discoveries are yours to find.

**Make a separate save before opening the galaxy map.** Once you save, changing modes or uninstalling won’t undo discoveries or bring back collected wrecks. Choose Reveal or Manual before opening the map if you want to keep the fuel rewards.

![Shepard and Kaidan share coffee beside the Normandy. Shepard says, “They won’t cover guns or fuel. Not even a toothbrush!”](dist/NexusMods/No-Fuel-Gathering-Thumbnail-Wide-Walkway.png)

## Why I made it

I was aiming for 100% exploration and **7,800 Total Military Strength** for the ending I wanted. Every system stuck at 50% made me wonder whether I’d missed a war asset. I’d head back, dodge the Reapers and track down the last signal, only to find fuel for a ship with a full tank.

I can [refuel at the Citadel](https://www.gamerguides.com/mass-effect-3-legendary-edition/guide/exploration). If I run dry in transit, the Normandy [gets sent back to the cluster’s relay system](https://www.gamerguides.com/mass-effect-3-legendary-edition/guide/exploration/information/exploration-overview), where there’s usually a fuel depot. I also finish almost every playthrough with more credits than I know what to do with. Now I can spend some of them on fuel, just like in real life.

The 7,800 figure was my personal target. The mod leaves military strength and ending requirements unchanged.

## Five ways to play

1. **All systems on map open (default)**

   Mark every available fuel wreck across the galaxy as collected each time you open the map.

2. **After travel only**

   Opening the map leaves your starting system alone. Each relay jump or flight clears only your destination. Jump into Hades Gamma and you’ll clear Antaeus. The wreck in Cacus waits until you fly there.

3. **Current system on open and arrival**

   Clear the system you’re already in when you open the map, then clear every system you enter, including return visits. If you load a save in Cacus and open the map, this mode clears Cacus immediately.

4. **Reveal wrecks for manual pickup**

   See fuel markers without sending out a scan pulse. Fly to a marked wreck and collect its fuel normally.

5. **Manual scanning and pickup**

   Scan and collect as usual. Optional hints tell you how many wrecks remain without giving away their exact locations.

## As you progress

Each time you open the galaxy map, the mod checks what’s available in your save and skips hidden or locked locations. If a mission unlocks a new area, All systems and Reveal include it on the next map open. Travel modes handle newly available wrecks as you visit the relevant systems. Jumps and flights never repeat a galaxy-wide search.

## In-game settings

Load a save and open **Pause → Options → Mod controlled game settings**. If you use [Persistent Settings](https://www.nexusmods.com/masseffectlegendaryedition/mods/1705), the fuel controls appear alongside Field of View.

**Fuel gathering** changes the mode for the current save. Choose **Use installer default** to return to the shared installer choice. Apply your changes, reopen the map and save normally.

**Fuel notifications** starts On. Turn it off to silence automatic counts and manual hints without changing your collection mode.

## Reading the notifications

The first time you open the map on a save, the **No Fuel Gathering** welcome shows how many wrecks remained out of all unlocked wrecks before collection. It also tells you what your mode did. This welcome appears once even if notifications are off. Save afterward to keep it dismissed.

**Automatic modes** report how many wrecks were newly marked. If nothing changed, there’s no message.

**Manual and Reveal** show counts when you open the map in a system and after each jump or flight. For example, **System 0/1 · Cluster 2/4** means you’ve collected the only wreck here, but two more remain elsewhere in the cluster. Once the cluster is clear, hints stop. Manual pickup still uses the game’s normal notification.

## Requirements and installation

1. Close the game. Use [ME3Tweaks Mod Manager](https://me3tweaks.com/modmanager/) **9.0 or later** to back up a clean installation of **Mass Effect 3 Legendary Edition on Windows**.
2. Install the [LE3 Community Patch](https://www.nexusmods.com/masseffectlegendaryedition/mods/13) first to enable the Manual and Reveal installer choices. If you use Persistent Settings, install it first too.
3. Drag the intact **LE3 .7z** from the [Files tab](https://www.nexusmods.com/masseffectlegendaryedition/mods/3720?tab=files) into Mod Manager. Import it, select LE3, choose a mode and apply the mod. Install content mods before texture mods.
4. Make a separate save and check your mode before opening the galaxy map.

To update, import the new archive and reapply the mod. The source ZIP is for developers.

If version 0.1.2 failed to compile `NFG_FuelMode` at line 53, install 0.1.3 or newer and reapply your preferred mode.

## Compatibility and removal

The mod recognizes destroyed depots used by Expanded Galaxy Mod and Spectre Expansion Mod. Working depots stay usable. These maps have been checked offline. Full playthrough compatibility is still being tested.

Mods that replace the same [galaxy map functions](docs/Development.md#runtime) or edit the same options page may conflict.

To uninstall, reapply the mod in Mod Manager and select **Restore normal behavior**. Then remove `DLC_MOD_NoFuelGathering`. Removing the DLC alone leaves the map scripts active. To undo saved discoveries, load your pre-mod save. For an exact file rollback, restore a clean backup and reapply your other mods.

## Credits and feedback

Created by [Merculous](https://github.com/Merculous). GPT 6.3 Astra helped write the code.

The original mod code is available on [GitHub](https://github.com/Merculous/LE3-No-Fuel-Gathering) under [GPL-3.0-or-later](LICENSE). When [reporting a problem](https://github.com/Merculous/LE3-No-Fuel-Gathering/issues), please include your mode, system, cluster and any other galaxy map mods you use.

## Build and contribute

Run these commands in PowerShell from the repository root. They download verified tools, compile the mod and test it without a game installation.

```powershell
.\tools\Setup.ps1
.\.tools\pwsh\pwsh.exe -NoProfile -File tests\Test.ps1
```

For the full Windows check, run `.\tools\CI.ps1` from a clean Git checkout. It uses a verified portable copy of Mod Manager, builds twice in separate folders and compares the player 7z, source ZIP and both checksums.

To [check each branch push](docs/Development.md#local-push-checks) on your Windows PC, run `.\tools\Install-PushCheck.ps1` once per clone. A normal `git push` then tests the outgoing commit before sending it. No hosted runner is needed for this check. Only hosted Windows CI can update the preview.

See the [deployment guide](docs/Development.md#deploy-the-player-archive) for packaging and CI. Distribute the matching source with the installer. No game packages, third-party mods or tool binaries belong in this repository. This is an unofficial fan project.
