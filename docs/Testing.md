# Testing and release checklist

**0.1.0 is an offline-tested candidate.** Complete the live checks on a disposable or backed-up install before advertising gameplay compatibility.

## Automated checks

Run [setup](Development.md#first-build) first. Use a fresh PowerShell process for each command so different versions of the editor library cannot mix.

```powershell
$pwsh = '.\.tools\pwsh\pwsh.exe'
& $pwsh -NoProfile -File tests\Test.ps1
$game = 'D:\EA\Mass Effect Legendary Edition\Game\ME3'
& $pwsh -NoProfile -File tests\Test-Game.ps1 -Game $game -Inventory
$manager = "$HOME\Documents\ME3TweaksModManager\ME3TweaksModManager.exe"
& $pwsh -NoProfile -File tests\Test-Manager.ps1 -Manager $manager
```

Substitute your paths. Neither local check installs the mod or starts LE3. The manager check opens the desktop application in compiler mode and may leave it open.

| Check | What a pass means |
| --- | --- |
| [CI](../.github/workflows/ci.yml) and [Test.ps1](../tests/Test.ps1) | Two builds agree byte for byte. ZIP layout, checksums, installer dependencies, M3M headers, function signatures, mount, menu transitions and talk table references pass. |
| [Behavior tests](../tests/Test-Behavior.ps1) | The packaged function bodies execute against synthetic objects after mechanical syntax translation to C#. Cases exercise restoration, arrival, repeated visits, overrides, hints, newly eligible locations, active depots and unrelated objects. This simulation cannot validate UE3 native calls. |
| [Test-Game.ps1](../tests/Test-Game.ps1) | Legendary Explorer compiles each pair of functions against a fresh in-memory copy of the supplied LE3 package, then chains mode changes and Restore. Each pass serializes, reopens and decompiles the output. The installed package hash must stay unchanged. |
| [Test-Maps.ps1](../tests/Test-Maps.ps1) | Runs inside the game check. Checks local ID collisions and walks live package references. Optional `-Inventory` writes `.work/depots.csv` with map, cluster, system, relay, coordinates, class and export number. Names fall back to IDs if English text is unavailable. |
| [Test-Manager.ps1](../tests/Test-Manager.ps1) | M3's `--compilemergemod` reconstructs all six merges from local manifests. The targets and script text agree. The interactive installer and game are separate checks. |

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

- [ ] Import the player ZIP into M3 and run its deployment checks. Verify one default, one selectable mode at a time, and no extra hidden options visible. Check that Manual and Reveal need the Community Patch and automatic modes remain available without it.
- [ ] Load a save with a known uncollected wreck. Open the map in the default mode. Check no reward, fuel animation, hint or scan pulse. Confirm ordinary war assets remain discoverable and completion reaches 100% when only fuel was missing.
- [ ] For **After travel only**, open and reopen in a system with a wreck. Leave it untouched. Jump to Antaeus in Hades Gamma, then fly to Cacus. Only the destination should clear at each step. Check a return trip and returning from a planet detail view.
- [ ] Repeat with **Current system on open and arrival**. Verify the starting system clears too. Check galaxy, cluster, system and planet views for correct controls, markers, title, tank and alert display.
- [ ] Use **Reveal** to expose markers without an alert pulse or automatic visit. Verify normal pickup adds fuel. In **Manual**, verify a normal scan is still necessary. Confirm hints start enabled in both.
- [ ] Check both fractions on map open in a system, on relay arrival and on flight. A system with no remaining wrecks still shows the cluster count. A depleted cluster stays quiet. Check that normal pickups reduce the next hint and rapid transitions do not duplicate messages.
- [ ] Open **Mod Settings → No Fuel Gathering**, change modes and toggle hints. Confirm automatic choices hide hints. Save, reload, switch to another save and return. Check **Use installer default**. Verify the two saves remain independent.
- [ ] Advance a mission that unlocks a new area. Reopen the map and verify only newly eligible wrecks change. Repeat with a working EGM station, a destroyed one and the Spectre map. Check EGM's own exploration display setting separately.
- [ ] Reapply a different installer choice, then **Restore normal behavior**. Check that the menu disappears, normal scanning resumes and recorded visits stay recorded. Verify a pre-mod save still works.

## Publish

1. Confirm the DLC name, plot and string IDs with the modding community and recheck the [LE3 mount database](https://me3tweaks.com/mods/known_dlc_mods?game=6). Test any ID changes on fresh saves. Do not change IDs after release without a migration plan.
2. Record the live results and known conflicts. Update the version and status in [moddesc.ini](../src/moddesc.ini) and the [README](../README.md). Rebuild and rerun the checks on the final commit.
3. From the clean commit, run `& $pwsh -NoProfile -File tools\Source.ps1`. Publish the player ZIP, matching source ZIP and both SHA-256 files together. In CI, extract the outer artifact first. Never publish the local tool cache, inventory, personal saves, game packages or third-party mod files.
