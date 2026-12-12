# Writing tests

Patterns that proved themselves in ZEIC (self test, 24 suites) and CIGS (autotest, 5 suites).

## What to test
- **Config and loading:** CfgPatches exist, `requiredAddons[]` right, every function compiled (iterate `CfgFunctions` >> tag and check `missionNamespace getVariable [...]` is code). Cheap and catches broken builds.
- **The real chain, not just the function:** spawn a unit/building and let the mod's event handlers, queues and PFHs do their work (CIGS liveFactions: EntityCreated -> queue -> items). Then check the end state.
- **UI:** open the dialog by its function, drive its controls (`lbSetCurSel`, set slider), confirm, check that it closed and acted (ZEIC T14). Closing a display can take a frame: wait for `isNull findDisplay <idd>` with a timeout.
- **Every loaded modset:** iterate config (`configClasses` over CfgVehicles with the mod's property) instead of hardcoding classes, so the same suite covers RHS, 3CB, CDLCs when those profiles are loaded (CIGS officers).
- **Regressions:** a fixed bug gets a check named after its issue (`fill is queued, not done in the same frame (#22)`).

## Rules
- **One test per behaviour, several checks per test.** A test is what shows up as BEGIN/END with a result; its checks are the lines in between. ZEIC's old `T8.1`-`T8.10` (one feature, ten checks) become one test with ten checks.
- **Ids come from the order** (`T<suite>.<test>`). Add new tests at the end of their suite, new suites at the end of the list; removing or inserting shifts the ids after it.
- **Share setup through `_ctx`**, the suite's hashmap - not through globals. Tests of a suite run in order, so a later test can use what an earlier one set up; check that it is there (`_ctx getOrDefault ["houses", []]`) and skip if not.
- **Script errors:** SQF logs most runtime errors and carries on, so the test may still report PASSED. The runner puts every `Error in expression` on the test that was running and counts that test as failed.
- **Detail on failure:** pass the value you looked at (`check`'s 3rd argument) or use `checkEqual`. "FAIL T2.2" alone sends the reader into the code.
- **Timeouts everywhere:** `autotest_fnc_waitFor` instead of bare `waitUntil`. A test is ended after its own timeout (default 120 s, 3rd entry of the test) and fails; give long tests a fitting one.
- **`uiSleep`, not `sleep`,** where the game may be paused or there is no mission time.
- **Frame-exact checks unscheduled:** to check "queued, not done in the same frame", start it inside `isNil { ... }` so nothing runs in between (ZEIC T8.1).
- **Skip, don't fail,** when the environment lacks what a test needs (mod, DLC, terrain): `["ZEN not loaded"] call autotest_fnc_skip` and `exitWith`.
- **Messages** for context that isn't a check: `["spawned 5 houses at " + str _pos] call autotest_fnc_log` - shown indented under the test.
- **Clean up:** delete spawned objects and groups, restore changed CBA settings (`CBA_settings_fnc_set` writes to the profile and persists), restore the player's gear. Exception: a suite meant for inspection may leave objects - say so in its header.
- **Test area:** spawn fixtures on a grid away from the player, e.g. a helper `[_class, _index]` that places spot `_index` at `_origin vectorAdd [150 * (_index mod 8), 150 * floor (_index / 8), 0]`. Helpers go into `helpers\` under their own tag (`class autotest_helper` in `description.ext`, ZEIC's `autotest_helper_fnc_spawn`) - inside `autotest_suite` they would run as suites.
- **Server and player:** suites run in SP preview, so both `isServer` and `hasInterface` are true. Don't guard a suite away by locality unless it really needs a dedicated server.

## Macros in the mission
Mission scripts don't get the mod's `script_component.hpp` automatically. Include it by its PBO path (the addon's `$PBOPREFIX$`) at the top of a suite, and `PFUNC`, `PVAR`, `QPVAR` and the addon's own defines work as in the mod: `#include "\zrn\ZEIC\addons\core\script_component.hpp"` (verified in game with ZEIC's dev build, 2026-11-27). Without it, use the global names (`ZEIC_fnc_interiorFill_start`, `ZEIC_queue`).

## Mod-specific mission setup
`init.sqf` and `init3DEN.sqf` are the template's - don't edit them per mod. Setup a mod's tests need before they run goes into the mission's **`initServer.sqf`**, which runs before `init.sqf` starts the suites:
- CBA settings the tests rely on (CIGS: AI cigs chance 1, delay 5, all sides) - `CBA_settings_fnc_set` with the "server" source;
- the test area origin for a spawn helper (ZEIC: `ZEIC_dev_origin`);
- putting the player on the ground on a real terrain (mission.sqm can't know the terrain height).

Mission config a suite reads (`missionConfigFile`) goes into the autotest mission's `description.ext`, e.g. ZEIC's `CfgZEIC` templates and `CfgZEIC_Modifiers` - a test that passed in the old test mission may have read them from there.

## Which terrain
VR is the template's default: loads fastest, nothing in the way. A mod may run its autotest on a real terrain instead - rename the mission (`autotest.Altis`), point the `[autotest]` profile at it and keep everything else the same. ZEIC does: its collision check (a unit placed on a box) passes on Altis and fails on VR every time, and its old self test ran on Altis.

## More than one mission
For a second environment (e.g. Altis for stress tests on real buildings, ZEIC):
1. Copy `autotest.VR` to `autotest.Altis` (keep `autotest\` identical; `tests\` and the suite list may differ) and place the player in `mission.sqm`.
2. Add a profile: `[autotest_altis]` with `mission = "autotest.Altis"`.
3. Run it: `.\tools\autotest.ps1 default -Mission autotest_altis`.
- Flat, empty test area on Altis: the salt lake near Almyra (ZEIC uses `[23500, 18200, 0]`). Check flatness in a setup step (`surfaceNormal` at each spot) and skip if it isn't.
- VR stays the default: loads fastest and has nothing in the way.
