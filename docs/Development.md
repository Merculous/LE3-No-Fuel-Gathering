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

Use a fresh PowerShell process. The default uses M3's empty test target so it works without a game installation. Pass `-Game` with the LE3 directory to validate against a local installation. Neither option installs the mod.

```powershell
& $pwsh -NoProfile -NonInteractive -STA -File tools\Deploy.ps1
```

[Deploy.ps1](../tools/Deploy.ps1) runs Mod Manager's preflight checks, [deployment worker](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/9.2.2.138/MassEffectModManagerCore/modmanager/usercontrols/ArchiveDeploymentPanel.xaml.cs) and archive validation. The worker normally opens File Explorer after validating the archive. The script listens for the synchronous completion event and returns before that UI step. It tests this callback before deployment and stops if the event contract changes. Use the verified `.7z` and SHA-256 file in `dist` after all checks pass. Keep the 7z intact. Mod Manager needs independent access to `moddesc.ini` and the merge files. A conventional ZIP fails this check.

[M3.ps1](../tools/M3.ps1) reads the pinned manager's [single-file .NET manifest](https://github.com/dotnet/runtime/blob/main/src/installer/managed/Microsoft.NET.HostModel/Bundle/Manifest.cs) and loads its libraries in a separate process from the editor. The manager's deployment method is internal. Recheck the adapter and validation steps when upgrading M3. No application code is patched. M3 writes the current time into the archive. The build uses single-threaded compression and removes the timestamps with M3’s bundled 7-Zip library. It checks the packed data hash before and after that metadata change, then verifies each file and imports the result through M3.

For a manual [Mod Manager deployment](https://me3tweaks.com/guides/creating_dlc_mods), copy the staged folder into M3's LE3 mod library, refresh the library and use **Mod Utils → Developer Options → Deploy mod**. Validate the resulting 7z with `tests\Test.ps1 -Archive` as described in the [checklist](Testing.md).

Run `& $pwsh -NoProfile -File tools\Source.ps1` from the same clean commit for the matching source ZIP and checksum. For a game-specific bytecode check, run `tests\Test-Game.ps1` as described in the [checklist](Testing.md).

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
* In Manual and Reveal, an enabled hint reports the remaining and total wrecks in the current system and cluster. Visited wrecks count toward the total. Unvisited stations count only if they can be scanned. An empty cluster suppresses the hint.

### Source map

| Edit | File |
| --- | --- |
| Labels, defaults and mode numbers | [options.json](../src/options.json) |
| Installer and version | [moddesc.template.ini](../src/moddesc.template.ini) |
| Hooks | [Initialize.uc](../src/Initialize.uc), [ObjectVisited.uc](../src/ObjectVisited.uc) |
| Scope and settings | [Mode.uc](../src/Mode.uc), [Open.uc](../src/Open.uc), [Arrival.uc](../src/Arrival.uc) |
| Eligibility, state changes and hints | [Wrecks.uc](../src/Wrecks.uc), [Reveal.uc](../src/Reveal.uc), [Hints.uc](../src/Hints.uc) |
| Welcome and automatic counts | [Welcome.uc](../src/Welcome.uc), [Collected.uc](../src/Collected.uc) |
| Menu, sliders and strings | [BioUI.xml](../src/BioUI.xml), [Option.uc](../src/Option.uc), [strings.json](../src/strings.json) |

[Build.ps1](../tools/Build.ps1) assembles both map hooks and creates two new subclasses of `SFXGUI_OptionsObject` from [Option.uc](../src/Option.uc). [Compile.ps1](../tools/Compile.ps1) calls [M3’s manifest compiler](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/9.2.2.138/MassEffectModManagerCore/modmanager/objects/mod/merge/MergeModLoader.cs) to compile six M3M v2 files. This format requires Mod Manager 9.0 or later. The only embedded assets are the generated UnrealScript sources. M3 compiles the final bytecode against each player's game on installation. Its bundled compiler (6.5) rejects qualified parameter types accepted by the standalone editor (6.6). Keep `TextSliderOption` and `OptionText` unqualified inside the menu handler. [Read-Merges.ps1](../tests/Read-Merges.ps1) uses M3's own parser to check every script in every merge. Restore reinstates normal map behavior and removes the menu references. Unused class definitions can remain until a clean restore. No ASI, executable or PCC is distributed.

[Menu.ps1](../tools/Menu.ps1) generates a single-player DLC with no save dependency, three configuration variants and eight talk tables with English text. The `DLC_MOD_LE3Patch` installer check controls Manual and Reveal. The optional [Persistent Settings](https://www.nexusmods.com/masseffectlegendaryedition/mods/1705) component contributes a Field of View page. When installed, the `WithFov` alternate removes that exact page entry and adds it back with the two extra slots. The original Field of View handler stays untouched. Without that component the mod registers a standalone page. Restore uses an empty configuration.

Both controls are specific to a loaded save. Settings apply when the options menu saves, then the map reads the current selection when it opens. No profile field is used. Other mods changing this same page or using the same content option slots may conflict.

### Save data and identifiers

| Identifier | Use |
| --- | --- |
| `DLC_MOD_NoFuelGathering`, mount 19374 | Single-player settings DLC |
| TLK 73819370–73819373 and 73819380–73819389 and 73819392–73819405 | Mod name, metadata, choices and descriptions |
| `OPTION_CONTENT_2` and `OPTION_CONTENT_3` | Fuel gathering and Fuel notifications. The optional FOV entry uses slot 1. |
| Plot int 54874 | 0 follows the installer, 1 clears all systems, 2 clears after travel, 3 includes the starting system, 4 reveals and 5 keeps normal scanning. |
| Values 10–15 | Same modes with notifications off. Existing 0.1.1 values 10, 14 and 15 remain valid. |
| Plot bool 54875 | Marks the welcome as shown. Set only after requesting the first notification. The old 54873 menu flag is unused. |

The welcome counts available wrecks before collection. On that first open, even the travel and manual modes inspect the unlocked galaxy for counts, with writes restricted to the selected scope. Subsequent opens still use current map objects. The welcome flag never guards a collection or discovery pass. Later automatic messages count confirmed transitions to visited and suppress zero. A manual hint is included in the welcome when applicable.

IDs are provisional until checked against current community allocations. Visits and scan flags persist independently of the mode choice.

## Local push checks

Run `.\tools\Install-PushCheck.ps1` once in a trusted Windows clone. The installer copies a [pre-push hook](https://git-scm.com/docs/githooks#_pre_push) and [check script](../tools/Check-Push.ps1) into this clone’s Git hooks directory. It won’t replace a different hook or change global Git settings. To remove the check, run `.\tools\Install-PushCheck.ps1 -Uninstall`.

Git runs the checks during a normal branch push. Each distinct outgoing commit at the tip of a branch gets a temporary detached checkout. Uncommitted edits stay in your working directory. A failed check blocks the push. Pushing the same tip to two branches runs one check. Tags, deletions and pushes with nothing to update skip the build.

This runs code from the commits you choose to push. Review contributions before pushing them from this PC. There is no background service. A push waits for local compilation and tests, then Git can send the commits. The packages stay under `dist/ci/<commit>/`. No local job uploads them or writes a GitHub check result.

## Continuous integration and releases

From a clean checkout, run the same check as [GitHub Actions](../.github/workflows/ci.yml) in 64-bit Windows PowerShell. It needs Git and Windows tar. It runs without an installed copy of M3, LE3, Docker or a GitHub login.

```powershell
.\tools\CI.ps1
```

[CI.ps1](../tools/CI.ps1) makes two source ZIPs from the same commit and builds each one in a separate directory. Each pass extracts the pinned tools from verified downloads, compiles the merges, configuration and talk tables, runs the tests, deploys with M3 and checks the deployed archive. The only shared cache is the three upstream downloads in `.tools`. After the first download this works offline.

Both the hook and GitHub Actions use the same portable Mod Manager. The build verifies the upstream download and the extracted executable, loads its libraries, parses scripts with its UnrealScript compiler and tests the installer on an empty LE3 target. Checking final game bytecode separately requires local game files. See [Testing](Testing.md).

The two player archives, two source archives and their checksums must match byte for byte across passes. Verified outputs go to `dist/ci/<commit>/`. The source ZIP stores the Git commit ID in its comment and uses UTC timestamps. The temporary builds are removed after each run. For testing edits before a commit, use the [first build](#first-build) commands instead.

[Windows mod CI](../.github/workflows/ci.yml) uses the hosted [Windows 11 Arm image](https://github.com/actions/runner-images/blob/main/images/windows/Windows11-Arm64-Readme.md). It checks the runner before checkout and launches the pinned x64 PowerShell under [Windows x64 emulation](https://learn.microsoft.com/en-us/windows/arm/apps-on-arm-x86-emulation). Each build checks that the compiler runs as x64. A successful build uploads all four files as one artifact. Extract the outer artifact before importing the player 7z.

For a scheduling check, open **Actions → Windows mod CI → Run workflow**, select either `windows-11-arm` or `windows-2025` and check **Check runner availability and installed tools only**. This skips checkout, downloads and packaging. Leave it unchecked to run both builds on the selected image. Manual runs, pull requests and branch pushes outside main have read-only repository permissions.

A push to this repository’s `main` runs the checks and release on one Windows machine. The release step receives its token only after both builds and artifact upload succeed. [Publish.ps1](../tools/Publish.ps1) checks the source commit and checksums. It uploads commit-specific filenames, moves the `preview` tag forward, verifies remote digests, then retires previous preview assets. The [rolling prerelease](https://github.com/Merculous/LE3-No-Fuel-Gathering/releases/tag/preview) is separate from a stable release.

Local checks never push or publish. Only the hosted Windows `preview` job receives a write token. The publication script rejects `-Publish` outside that job. If a runner is unavailable, local verification can still finish and the existing download stays available until the next successful hosted main build.

## References

Start with the [Legendary Explorer getting-started guide](https://github.com/ME3Tweaks/LegendaryExplorer/wiki/Legendary-Edition-Modding%3A-Getting-Started). Refer to the [M3 descriptor reference](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/staticfiles/documentation/moddesc.ini.md) when changing the installer and the [M3 merge reader](https://github.com/ME3Tweaks/ME3TweaksModManager/blob/9.2.2.138/MassEffectModManagerCore/modmanager/objects/mod/merge/v1/MergeMod1.cs) when changing the merge format. Gameplay details above were checked against local LE3 exports.
