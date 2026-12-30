# No Fuel Gathering

A galaxy map mod for **Mass Effect 3 Legendary Edition on Windows** by [Merculous](https://github.com/Merculous). GPT 6.3 Astra helped write the code.

**[Download the rolling prerelease](https://github.com/Merculous/LE3-No-Fuel-Gathering/releases/tag/preview)** · [Testing checklist](docs/Testing.md) · [Developer guide](docs/Development.md)

The default mode marks available fuel wrecks as collected every time you open the galaxy map. Your fuel gauge stays where it was. **Make a separate save before opening the map.** Once you save those visits, changing modes or uninstalling cannot bring the wrecks back.

![Shepard and Kaidan share coffee beside the Normandy. Shepard says, “They won’t cover guns or fuel. Not even a toothbrush!”](dist/NexusMods/No-Fuel-Gathering-Thumbnail-Wide-Walkway.png)

## Why I made it

I wanted 100% exploration and at least **7,800 Total Military Strength** for the ending I was aiming for. A system stuck at 50% meant another search for a possible war asset. Sometimes the only thing left was fuel.

I can [refuel at the Citadel](https://www.gamerguides.com/mass-effect-3-legendary-edition/guide/exploration). Even if I run out in transit, the Normandy [returns to the cluster’s relay system](https://www.gamerguides.com/mass-effect-3-legendary-edition/guide/exploration/information/exploration-overview), where I can usually find a depot. I finish almost every playthrough with more credits than I know what to do with. Now I can spend some of them on fuel, just like in real life.

7,800 was my personal target. The mod leaves ending requirements, war assets, missions, credits, probes, working fuel depots and travel costs alone. You still have to find everything else.

## Install or update

**Use 0.1.3 or newer.** Version 0.1.2 can fail while compiling `NFG_FuelMode` at line 53. If you saw that error, import the corrected archive and reapply your preferred mode. If the preview still lists 0.1.2, wait for the next build.

1. Close the game. Use [ME3Tweaks Mod Manager](https://me3tweaks.com/modmanager/) **9.0 or later** to back up a clean LE3 installation. Install content mods before texture mods.
2. Install the [LE3 Community Patch](https://www.nexusmods.com/masseffectlegendaryedition/mods/13) first for the Manual and Reveal installer choices. If you use its Persistent Settings option, install that first too.
3. Download the **LE3 .7z** from the prerelease and drag it intact into Mod Manager. Import it, select LE3 and apply it. The source ZIP is for developers. Reapply the mod after importing an update, even if you keep the same mode.
4. Choose a mode before opening the galaxy map. The preselected mode clears available wrecks across the galaxy. Pick Manual or Reveal to keep the fuel rewards.

## Pick one mode

| Installer choice | What happens |
| --- | --- |
| **All systems on map open** (default) | Clear every available fuel wreck across the galaxy. |
| **After travel only** | Clear only the destination of a relay jump or flight. Opening the map in place leaves the starting system alone. |
| **Current system on open and arrival** | Clear the starting system and each destination, including return visits. |
| **Reveal wrecks for manual pickup** | Show markers without a scan pulse. Fly to the wrecks and collect fuel normally. |
| **Manual scanning and pickup** | Scan and collect as usual, with optional counts. |

The three automatic modes discard the reward. For example, jumping into Hades Gamma at Antaeus in **After travel only** clears Antaeus. Cacus waits until you fly there.

Each map open uses the current save’s unlocks. Hidden and locked wrecks are skipped. If a mission unlocks another system, **All systems** and **Reveal** pick it up on the next map open. Travel modes keep their normal scope. Jumps and flights never repeat a galaxy-wide sweep.

## Change one save

With a save loaded, open **Pause → Options → Mod controlled game settings**. If you use Persistent Settings, the controls share the page with Field of View. The fuel controls are available during play.

- **Fuel gathering** selects a mode for this save. **Use installer default** returns to the shared installer choice.
- **Fuel notifications** starts **On**. Switch it off to silence automatic counts and manual hints without changing collection mode.

Apply your choices, reopen the map and save normally. Other saves keep their own settings.

## What the counts mean

The first time you open the map on a save, the **No Fuel Gathering** welcome shows **remaining / total unlocked** before collection and describes what your mode did. Save afterward to keep it dismissed. Updating the mod won’t replay the welcome, but loading an earlier save can.

- **Automatic modes** show how many wrecks were newly marked. Zero is silent. The welcome covers the first open even if notifications are off.
- **Manual and Reveal** show remaining / total for the current system and cluster on map open in a system and after travel. The first hint appears with the welcome. An empty cluster stays quiet. Pickup still uses the game's normal message.

For example, **System 0/1 · Cluster 2/4** means two wrecks remain elsewhere in the cluster. The game keeps its own rules for when exploration percentages appear.

## Switch or remove

Reapply the installer to change the shared default. Choose **Restore normal behavior** to disable collection, notifications and the menu. Then you can remove `DLC_MOD_NoFuelGathering` in Mod Manager. Removing that DLC alone leaves the map scripts active. For an exact file rollback, restore a clean backup and reapply your other mods. Load your pre-mod save to undo discoveries.

Mods replacing either [map function](docs/Development.md#runtime) or editing the same options page can conflict. This is a test build. Live menu, notification and save checks are still in progress.

## Build and contribute

Run these commands in PowerShell from the repository root. They download verified tools, compile the mod and test it without a game installation.

```powershell
.\tools\Setup.ps1
.\.tools\pwsh\pwsh.exe -NoProfile -File tests\Test.ps1
```

For the full Windows check, run `.\tools\CI.ps1` from a clean Git checkout. It uses a verified portable copy of Mod Manager, builds twice in separate folders and compares the player 7z, source ZIP and both checksums.

To [check each branch push](docs/Development.md#local-push-checks) on your Windows PC, run `.\tools\Install-PushCheck.ps1` once per clone. A normal `git push` then tests the outgoing commit before sending it. No hosted runner is needed for this check. Only hosted Windows CI can update the preview.

See the [deployment guide](docs/Development.md#deploy-the-player-archive) for packaging and CI. This project's original code is [GPL-3.0-or-later](LICENSE). Distribute the matching source with the installer. No game packages, third-party mods or tool binaries belong in this repository. This is an unofficial fan project.
