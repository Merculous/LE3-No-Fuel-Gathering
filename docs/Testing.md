# Testing and release checklist

**0.1.4 is a prerelease.** The one-time welcome now names the mod in its title. Complete the live checks on a disposable or backed-up install before advertising gameplay compatibility.

## Automated checks

For a clean Git checkout, run `.\tools\CI.ps1` in 64-bit Windows PowerShell. The [two-build check](Development.md#continuous-integration-and-releases) fails if a single byte of either package or checksum differs. No game installation is needed.

For individual checks and optional game validation, run [setup](Development.md#first-build) first. Use a fresh PowerShell process for each command so different versions of the editor library cannot mix.

```powershell
$pwsh = '.\.tools\pwsh\pwsh.exe'
& $pwsh -NoProfile -File tests\Test.ps1
$game = 'D:\EA\Mass Effect Legendary Edition\Game\ME3'
& $pwsh -NoProfile -NonInteractive -STA -File tools\Deploy.ps1 -Game $game
$archive = '.\dist\No-Fuel-Gathering-LE3-0.1.4.7z'
& $pwsh -NoProfile -File tests\Test.ps1 -Archive $archive
& $pwsh -NoProfile -STA -File tests\Test-Game.ps1 -Game $game -Inventory -Archive $archive
& $pwsh -NoProfile -STA -File tests\Test-Game.ps1 -Game $game -Archive $archive -Editor
$manager = "$HOME\Documents\ME3TweaksModManager\ME3TweaksModManager.exe"
& $pwsh -NoProfile -File tests\Test-Manager.ps1 -Manager $manager -Archive $archive
```

Substitute your paths. These checks leave the game closed and the mod uninstalled. The last command opens the desktop application in compiler mode and may leave it open. For a single game-free deployment, omit `-Game $game` from the deployment command and skip the last two commands.

| Check | What a pass means |
| --- | --- |
| [Test-PushCheck.ps1](../tests/Test-PushCheck.ps1) | Full CI exercises the hook against a local bare Git repository. It verifies that a failed test stops the push, duplicate tips run once, unrelated edits stay out of the build and an existing hook is preserved. Only local file transport is allowed during this test. |
| [CI](../.github/workflows/ci.yml) and [Test.ps1](../tests/Test.ps1) | Two builds agree byte for byte. Both Mod Manager and the standalone editor parse the packaged UnrealScript. M3M headers, function signatures, mount, menu transitions and talk table references pass. With `-Archive`, the deployed files match a fresh build and M3 can read each merge independently. |
| [Test-Installer.ps1](../tests/Test-Installer.ps1) | Invoked by Test.ps1. M3 parses the staged descriptor, checks the support link and resolves the default and dependencies with and without the Community Patch. It plans each eligible install against a simulated target and checks the selected merge and menu. For a deployed archive, the importer must report both `ValidMod` and `DeployedWithM3`. |
| [Behavior tests](../tests/Test-Behavior.ps1) | The packaged function bodies execute against synthetic objects after mechanical syntax translation to C#. Cases cover starting views, travel, repeated visits, the welcome, notification counts and suppression, newly eligible wrecks, active depots, unrelated objects and Restore. [Slider tests](../tests/SliderCases.cs) cover changing modes, toggling notifications and resetting defaults. This simulation cannot validate UE3 native calls. |
| [Test-Game.ps1](../tests/Test-Game.ps1) | The default uses Mod Manager’s bundled compiler. Add `-Editor` to check the standalone compiler separately. Each compiles the options classes and map hooks against a fresh in-memory copy of the supplied LE3 package, then chains mode changes and Restore. Each pass serializes, reopens and decompiles the output. The installed package hash must stay unchanged. |
| [Test-Maps.ps1](../tests/Test-Maps.ps1) | Runs inside the game check. Checks local ID collisions and walks live package references. Optional `-Inventory` writes `.work/depots.csv` with map, cluster, system, relay, coordinates, class and export number. Names fall back to IDs if English text is unavailable. |
| [Test-Manager.ps1](../tests/Test-Manager.ps1) | M3's `--compilemergemod` reconstructs all six merges from local manifests. The resulting files match the packaged merges byte for byte. The interactive installer and game are separate checks. |

### Local inspection baseline

| Galaxy map provider | Reachable depot objects | Total non-default depot exports |
| --- | ---: | ---: |
| Base game | 62 | 62 |
| Each of the three expansion maps and the official patch map | 69 | 69 |
| Expanded Galaxy Mod 1.0.6 | 84 | 86 |
| Spectre Expansion Mod 1.4.1.1 | 92 | 94 |

These are alternative maps. Do not add the counts together. The inspected setup loaded Spectre's map. The two unlinked objects in each modded map are excluded. A reachable object can still be locked or a working station. Actual counts depend on plot conditions in the save. Use a clean installation for the official baseline as well as a modded profile for compatibility testing.

## Live checks before release

Use separate manual saves with a partially empty tank. Record the LE3 build, installed mods, mode and fuel gauge before and after each check. Compare fuel in place so travel costs are not mistaken for a reward.

- [ ] Drag the intact player 7z into M3 and confirm there is no improper deployment warning. Verify one default, one selectable mode at a time, and no extra hidden options visible. Check that Manual and Reveal need the Community Patch and automatic modes remain available without it.
- [ ] Apply the default **All systems on map open** mode. Confirm the installer finishes without an `NFG_FuelMode` or `NFG_FuelHints` error. Repeat when upgrading from the previous installation.
- [ ] Load a save with a known uncollected wreck. Open the map in the default mode. Verify the welcome shows the pre-collection remaining / total unlocked and the actual number gathered. Check for no extra count, fuel award, fuel animation or scan pulse. Confirm ordinary war assets remain discoverable and completion reaches 100% when only fuel was missing.
- [ ] Save and reload. Check the welcome stays dismissed, including after an update from 0.1.3. Reopen the map with no new wrecks and confirm silence. On a fresh save, verify the title reads **No Fuel Gathering** and the subtitle reads “Thanks for installing, Commander!” Repeat for each mode and check the wording fits on screen.
- [ ] For **After travel only**, open and reopen in a system with a wreck. Leave it untouched. Jump to Antaeus in Hades Gamma, then fly to Cacus. Only the destination should clear at each step. Verify one count per arrival with new wrecks and no message on an empty return trip. Check returning from a planet detail view.
- [ ] Repeat with **Current system on open and arrival**. Verify the starting system clears too. Check galaxy, cluster, system and planet views for correct controls, markers, title, tank and alert display.
- [ ] Use **Reveal** to expose markers without an alert pulse or automatic visit. Verify normal pickup adds fuel. In **Manual**, verify a normal scan is still necessary. Confirm hints start enabled in both and appear with the first welcome in a system with fuel in the cluster. Picking up fuel should show only the game’s own pickup message.
- [ ] Check both fractions on map open in a system, on relay arrival and on flight. A system with no remaining wrecks still shows the cluster count. A depleted cluster stays quiet. Check that normal pickups reduce the next hint and rapid transitions do not duplicate messages.
- [ ] With a save loaded open **Pause → Options → Mod controlled game settings**. Verify both sliders. Repeat with and without Persistent Settings. With it installed, confirm Field of View still works on the same page.
- [ ] Change **Fuel gathering** and **Fuel notifications**, apply and reopen the map. The switch should start On. Turn it off and verify that automatic counts and manual hints stay off when switching modes. Check that newly unlocked wrecks still clear in automatic modes. Set it back to On. Test **Use installer default**, save, reload, switch to another save and return.
- [ ] Advance a mission that unlocks a new area. Reopen the map and verify only newly eligible wrecks change. Check that the default reports exactly the new count. Reopen and verify silence. Repeat with a working EGM station, a destroyed one and the Spectre map. Check EGM's own exploration display setting separately.
- [ ] Reapply a different installer choice, then **Restore normal behavior**. Check that the menu disappears, normal scanning resumes and recorded visits stay recorded. Verify a pre-mod save still works.

## Before a stable release

The [rolling prerelease](https://github.com/Merculous/LE3-No-Fuel-Gathering/releases/tag/preview) updates after a successful main build. Complete these checks before marking a release stable.

1. Confirm the DLC name, plot and string IDs with the modding community and recheck the [LE3 mount database](https://me3tweaks.com/mods/known_dlc_mods?game=6). Test any ID changes on fresh saves. Do not change IDs after release without a migration plan.
2. Record the live results and known conflicts. Update the version in [moddesc.template.ini](../src/moddesc.template.ini) and the [README](../README.md). Check that **Mod website** in Mod Manager opens [No Fuel Gathering on Nexus Mods](https://www.nexusmods.com/masseffectlegendaryedition/mods/3720). Rebuild and rerun the checks on the final commit.
3. From the clean commit, run `& $pwsh -NoProfile -File tools\Source.ps1`. Publish the M3 player 7z, matching source ZIP and both SHA-256 files together. Never publish the local tool cache, inventory, personal saves, game packages or third-party mod files.
