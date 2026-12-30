# No Fuel Gathering

A galaxy map mod for **Mass Effect 3 Legendary Edition on Windows**. [Project page](https://github.com/Merculous/LE3-No-Fuel-Gathering)

**Test build 0.1.1.** The default mode silently marks available fuel wrecks as collected when you open the galaxy map. Your fuel gauge stays where it was. **Make a separate save before opening the map.** Once you save those visits, changing modes or uninstalling cannot bring the wrecks back.

## Why I made it

I wanted 100% exploration and at least **7,800 Total Military Strength** for the ending I was aiming for. Seeing a system stuck at 50% meant another search for a possible war asset. Sometimes the only thing left was fuel. Since [docking at the Citadel already refuels the Normandy](https://www.gamerguides.com/mass-effect-3-legendary-edition/guide/exploration), I wanted to spend that time looking for discoveries that matter to the war effort.

7,800 was my personal target. The mod leaves ending requirements, war assets, missions, credits, probes, working fuel depots and travel costs alone. You still have to find everything else.

## Pick one mode

| Installer choice | What happens |
| --- | --- |
| **All systems on map open** (default) | Silently clear available wrecks across the galaxy. Reopening the map picks up newly unlocked locations. |
| **After travel only** | Clear the destination of a relay jump or flight. Reopening the map in place leaves the starting system alone. |
| **Current system on open and arrival** | Clear the starting system too, then each destination, including return visits. |
| **Reveal wrecks for manual pickup** | Reveal wreck markers without a scan pulse. Fly to them and collect fuel normally. |
| **Manual scanning and pickup** | Scan and collect as usual, with optional counts. |

Automatic modes discard the reward and stay silent. They don't fill or empty the tank. For example, jumping into Hades Gamma at Antaeus in **After travel only** clears Antaeus. Cacus waits until you fly there.

## Install

1. Close the game. Use [ME3Tweaks Mod Manager](https://me3tweaks.com/modmanager/) to back up a clean LE3 installation. Install content mods before texture mods. Keep a pre-mod save.
2. Install the [LE3 Community Patch](https://www.nexusmods.com/masseffectlegendaryedition/mods/13) first for **both manual modes** and in-game settings. The automatic installer choices work without the patch.
3. Drag **`No-Fuel-Gathering-LE3-0.1.1.7z`** directly into Mod Manager. Keep the archive intact. Import it, select **LE3** and apply the mod. Choose a mode before confirming.
4. To keep wrecks available for manual pickup, choose that mode before your first map open. Loading a save alone does not run the sweep.

If you saw the deployment warning with the **0.1.0 ZIP**, cancel that import and use the **0.1.1 7z**. Mod Manager created and validated the new archive. The source ZIP and CI downloads are for developers.

## Change one save

The installer sets the shared default. With the Community Patch, open **Pause → Mod Settings → No Fuel Gathering**, select a mode and reopen the map. Save normally to keep the choice. **Use installer default** clears this save's override. Other saves keep their own choices.

**Manual and Reveal start with hints on.** Choose **Disable fuel wreck hints** or **Enable fuel wreck hints** in Mod Settings. The hint appears when you open the map in a system or arrive by jump or flight. Each fraction means *remaining / total*. The cluster count includes the current system.

> **Fuel wrecks available**
>
> System 0/1 · Cluster 2/4

Here, two wrecks remain elsewhere in the cluster. When the cluster is empty, the mod stays quiet. Hidden and locked locations are skipped. The game keeps its own rules for when exploration percentages appear.

## Switch or remove

Reapply the installer to change the default. Choose **Restore normal behavior** to disable the two script changes and hide the menu. After that, the `DLC_MOD_NoFuelGathering` entry can be removed in Mod Manager. Removing just that entry leaves the script changes active. For an exact file rollback use a clean backup and reapply your other mods. Load your pre-mod save to undo discoveries.

A mod replacing either of the [two functions](docs/Development.md#runtime) can conflict. The official, EGM and Spectre map packages have been inspected offline. Live compatibility, menu behavior and saving still need [in-game verification](docs/Testing.md).

## Build and contribute

Run these commands in PowerShell from the repository root to download verified tools and test the mod without a game installation.

```powershell
.\tools\Setup.ps1
.\.tools\pwsh\pwsh.exe -NoProfile -File tests\Test.ps1
```

Follow the [deployment guide](docs/Development.md#deploy-the-player-archive) to create a player archive using Mod Manager and a local LE3 installation. This project's original code is [GPL-3.0-or-later](LICENSE). Ship the matching source with redistributed builds. No game packages, third-party mods or tool binaries belong in this repository. This is an unofficial fan project.
