# Unattended launch: preview start and quit (verified 2026-11-27)

Verified in game on ZEIC (branch `autotest-prototype`): `hemtt launch default autotest` ran the preview, the tests and quit the game with no input, about 8 s from preview start to exit on VR. No `-autotest` startup parameter or cfg needed.

## The chain
1. `launch.toml`: `[autotest]` profile with only `mission = "autotest.VR"`, chained last. hemtt opens the mission in Eden.
2. `description.ext`: `debriefing = 0;` - otherwise the debriefing waits for Continue (singleplayer only; [Biki: Debriefing](https://community.bistudio.com/wiki/Arma_3:_Debriefing)).
3. `init3DEN.sqf`:
   - runs once per game session (`uiNamespace` flag `autotest_started`) - it runs again when the preview returns to the editor;
   - `[] spawn { waitUntil { !isNull findDisplay 313 }; uiSleep 3; do3DENAction "MissionPreview"; }`;
   - `add3DENEventHandler ["OnMissionPreviewEnd", ...]`: when `uiNamespace` `autotest_done` is set, add an `onChildDestroyed` handler to the main menu (`findDisplay 0`) that calls `BIS_fnc_shutdown` once child 313 closes, then `(findDisplay 313) closeDisplay 2`.
4. `init.sqf`: run the suites, set `autotest_done` in `uiNamespace`, `endMission "END1"` (or `"LOSER"`); `uiSleep 10` + `forceEnd` as fallback.

## Dead ends (tried, don't retry)
- `do3DENAction "Exit3DEN"` from script: no prompt, nothing happens.
- `BIS_fnc_shutdown` while Eden is open: no effect. Its whole body is `ctrlActivate ((findDisplay 0) displayCtrl 102)` (main menu Exit button) and `(findDisplay 3) closeDisplay 2` - it needs the main menu on top. ([Biki](https://community.bistudio.com/wiki/BIS_fnc_shutdown): "will only close the game once back to the main menu".)
- Scripts spawned from `init3DEN.sqf` die when the editor display closes - a spawned "close editor, then shut down" never reaches the second step. The last step must be a display event handler on display 0.
- Pass state between `init.sqf` and `init3DEN.sqf` through `uiNamespace` (lives for the whole game session) - `missionNamespace` belongs to the preview's mission. The verified chain uses `uiNamespace`; `missionNamespace` was not tried.

## Alternative: the -autotest startup parameter
Arma's `-autotest=<cfg>` ([Biki: Startup Parameters#autotest](https://community.bistudio.com/wiki/Arma_3:_Startup_Parameters#autotest)) plays the missions listed in the cfg and quits; a mission not ending as END1 writes `<AutoTest result="FAILED">` to the RPT. The cfg needs absolute or Arma-dir-relative mission paths, so it must be generated per machine. CIGS's old runner used it. Not needed with the chain above; kept here in case the chain breaks with a game update.
