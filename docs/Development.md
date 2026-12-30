# Building No Fuel Gathering

## First build

Use Windows x64 with Git and Windows tar. Start in the repository root. Building and testing the loose files needs no game, SDK or mod library.

```powershell
.\tools\Setup.ps1
$pwsh = '.\.tools\pwsh\pwsh.exe'
& $pwsh -NoProfile -File tests\Test.ps1
```

[Setup](../tools/Setup.ps1) downloads [Legendary Explorer 6.6.0.6689](https://github.com/ME3Tweaks/LegendaryExplorer/releases/tag/6.6.0.6689), [PowerShell 7.7.1](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.1) and [ME3Tweaks Mod Manager 9.2.2.138](https://github.com/ME3Tweaks/ME3TweaksModManager/releases/tag/9.2.2.138). It verifies SHA-256 and extracts them under `.tools`. The build works offline after setup. All three tools stay out of the mod and repository.

For loose files, run `& $pwsh -NoProfile -File tools\Build.ps1`. It prints the versioned staging folder under `.work/stage`. The repository stores the descriptor as a template so Mod Manager won't treat the source ZIP as a playable mod.

## Deploy the player archive

Use a fresh PowerShell process and substitute your LE3 path. This step requires a local copy of LE3 for validation. It leaves the game and your mod library untouched.

```powershell
$game = 'D:\EA\Mass Effect Legendary Edition\Game\ME3'
& $pwsh -NoProfile -NonInteractive -STA -File tools\Deploy.ps1 -Game $game
```

[Deploy.ps1](../tools/Deploy.ps1) runs Mod Manager's preflight checks, [deployment worker](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/9.2.2.138/MassEffectModManagerCore/modmanager/usercontrols/ArchiveDeploymentPanel.xaml.cs) and archive validation. M3 may highlight its working file in Explorer. Use the verified `.7z` and SHA-256 file in `dist` after all checks pass. Keep the 7z intact. Mod Manager needs independent access to `moddesc.ini` and the merge files. A conventional ZIP fails this check.

[M3.ps1](../tools/M3.ps1) reads the pinned manager's [single-file .NET manifest](https://github.com/dotnet/runtime/blob/main/src/installer/managed/Microsoft.NET.HostModel/Bundle/Manifest.cs) and loads its libraries in a separate process from the editor. The manager's deployment method is internal. Recheck the adapter and validation steps when upgrading M3. No application code is patched. The release check compares the **unpacked files** byte for byte because archive metadata can vary.

For a manual [Mod Manager deployment](https://me3tweaks.com/guides/creating_dlc_mods), copy the staged folder into M3's LE3 mod library, refresh the library and use **Mod Utils → Developer Options → Deploy mod**. Validate the resulting 7z with `tests\Test.ps1 -Archive` as described in the [checklist](Testing.md).

Run `& $pwsh -NoProfile -File tools\Source.ps1` from the same clean commit for the matching source ZIP and checksum. Hosted CI has no LE3 installation and publishes only the source bundle.

## Runtime

[ME3Tweaks merge mods](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/staticfiles/documentation/merge_mods.md) let us replace two UnrealScript functions in the player's own `SFXGame.pcc`. Shipping an entire galaxy map would displace maps supplied by DLC and other mods. Each installer choice updates the same two functions so an older choice cannot leave a second travel handler behind.

| Function | Responsibility |
| --- | --- |
| `BioSFHandler_GalaxyMap.Initialize` | Resolve the save override, process the initial view, then refresh the original title, camera, controls and fuel display. This is the only hook that walks the galaxy. |
| `SFXSystem.ObjectVisited` | Use the destination system during travel. Keep the original scan-marker rebuild, Reaper state reset and parent visit callback. |

The travel check uses the panel's `m_bInitialized` flag. LE3 clears it in `OnStart` and sets it in `Initialize`. This separates restoration of the starting view from later arrivals. The exact order of native events is a [live test](Testing.md). Neither hook polls each frame, edits files on disk or runs a scan pulse.

### Which objects count

The active `BioD_Nor_203aGalaxyMap.pcc` provides clusters, systems and planets. For a sweep, follow `Clusters → Systems → Planets` and skip missing, hidden and unusable objects. Avoid names in the localized UI. A war asset can have “fuel” in its name.

* Stock wrecks use `SFXGalaxyMapDestroyedFuelDepot`. Their exploration counter increments its completed count on `IsVisited()`. The system's percentage can also depend on a scanned feature.
* EGM and Spectre use `SFXGalaxyMapFuelDepotDestroyable` for both working and destroyed stations. Their `CanBeSystemScanned()` implementation checks destruction and usability. Test that predicate before touching any uncollected depot. Unknown classes are ignored.
* Automatic collection sets the missing system-scan flag and the visited flag, and removes an existing scan marker. It bypasses the wreck's visit event, which would call `AwardFuel()`. Already visited sites are unchanged.
* Reveal sets the scan flag only. Markers appear in the current system or as LE3 builds them upon entry. Manual makes no discovery writes. Normal pickup still uses the game's reward logic.
* When enabled, a single mini notification reports the remaining and total wrecks in the current system and cluster. Visited wrecks count toward the total. Unvisited stations count only if they can be scanned. No notification is requested if the cluster has none left.

### Source map

| Edit | File |
| --- | --- |
| Labels, defaults and mode numbers | [options.json](../src/options.json) |
| Installer and version | [moddesc.template.ini](../src/moddesc.template.ini) |
| Hooks | [Initialize.uc](../src/Initialize.uc), [ObjectVisited.uc](../src/ObjectVisited.uc) |
| Scope and settings | [Mode.uc](../src/Mode.uc), [Open.uc](../src/Open.uc), [Arrival.uc](../src/Arrival.uc) |
| Eligibility, state changes and hints | [Wrecks.uc](../src/Wrecks.uc), [Reveal.uc](../src/Reveal.uc), [Hints.uc](../src/Hints.uc) |
| Menu, hint switches and strings | [BioUI.xml](../src/BioUI.xml), [ManualDefault.xml](../src/ManualDefault.xml), [strings.json](../src/strings.json) |

[Build.ps1](../tools/Build.ps1) inserts the snippets into the hooks and moves their local declarations to the start of each function. M3M v1 stores the resulting text as JSON in a length-prefixed UTF-16LE string with no embedded assets. Restore omits the mod snippets and reinstates equivalent game behavior. No ASI, injected executable or replacement PCC is distributed.

[Menu.ps1](../tools/Menu.ps1) generates a single-player configuration DLC with no save dependency. It writes the mount, config and eight localized talk tables with English fallback text. The [Community Patch menu](https://www.nexusmods.com/masseffectlegendaryedition/articles/50) is extended with an expandable group of choices. A hidden installer check for `DLC_MOD_LE3Patch` controls Manual and Reveal. The [M3 alternates](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/staticfiles/documentation/alternates.md) select a config with the default hint switch for those two modes. Restore selects an empty config.

### Save data and identifiers

| Identifier | Use |
| --- | --- |
| `DLC_MOD_NoFuelGathering`, mount 19374 | Menu DLC. Mount flag 8 loads it in single player. |
| TLK 73819370–73819391 | Mod name, language metadata and menu text |
| Plot bool 54873 | Show or hide this mod's list of choices |
| Plot int 54874 | Per-save selection. 0 follows the installer, 1 clears the galaxy, 2 clears after travel, 3 includes the starting system, 4 reveals and 5 keeps normal scanning. |
| Values 10, 14, 15 | Hints off for the installer default, Reveal and Manual respectively. Switching back to the corresponding base choice enables them again. |

IDs are provisional until checked against current community allocations. No setting is written to the player profile. The game saves visits and scan flags independently of the mode choice. Changing the default or returning to manual play cannot undo a saved visit.

## References

Start with the [Legendary Explorer getting-started guide](https://github.com/ME3Tweaks/LegendaryExplorer/wiki/Legendary-Edition-Modding%3A-Getting-Started). Refer to the [M3 descriptor reference](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/staticfiles/documentation/moddesc.ini.md) when changing the installer and the [M3 merge reader](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/1c98d93e410c589cf48624e7e13aec02079d3bcd/MassEffectModManagerCore/modmanager/objects/mod/merge/v1/MergeMod1.cs) when changing the encoder. Gameplay details above were checked against local LE3 exports.
