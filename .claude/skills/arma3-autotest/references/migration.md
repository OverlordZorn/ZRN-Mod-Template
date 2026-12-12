# Migrating existing test setups

Both are one PR each in their repo, after the template change is merged. Run the old and the new setup once each and compare the check counts before removing the old one.

## ZEIC (in-mod self test)
State: 24 `fn_dev_test_*` suites plus `dev_check`, `dev_spawn`, `dev_selfTest` in `addons\core\functions\dev\`, run on postInit when `_ZEIC_DEV_ 1`; release builds set it to 0 through `.hemtt\hooks\pre_build\set_dev_flag.rhai`. Tests on Altis (Almyra) and VR.
1. Move each `fn_dev_test_<x>.sqf` to `autotest.<terrain>\tests\fn_<x>.sqf`; list them in `description.ext` in the order of `dev_selfTest`.
2. Turn each file's `// T<n> ...` groups into tests of that suite (`[name, { params ["_ctx"]; ... }]`), the `T<n>.<m>` checks into checks inside them. Locals shared between groups go into `_ctx`. Drop the ids from the check names - the framework numbers the tests.
3. `PFUNC(dev_check)` -> `autotest_fnc_check`; `PFUNC(x)` -> `ZEIC_fnc_x`; `PVAR(x)` -> `ZEIC_x`; `DEV_HOUSE` -> a define in the mission or the literal class.
4. `dev_spawn` and the test-area origin -> a mission helper (separate CfgFunctions tag, not a suite).
5. The SKIP for unknown terrains -> `autotest_fnc_skip`.
6. Two missions: `autotest.VR` (default) and `autotest.Altis` (`[autotest_altis]`), see writing-tests.md.
7. Remove the `dev` functions (keep `dev_benchTriggers` if still wanted), `script_dev.hpp`, `set_dev_flag.rhai`, and the `#if _ZEIC_DEV_` in `CfgFunctions.hpp`.
- ZEIC keeps its own macro setup and uses tabs in older files; new mission files follow the shared code style.

## CIGS (autotest mission + -autotest runner)
State: `autotest.VR` with `tests\*.sqf` loaded by `compileScript`, each suite with its own `_log`/`_check`, counting into `cigs_test_failed`; `tools\autotest.ps1` generates an `-autotest` cfg.
1. Turn each `tests\<x>.sqf` into `tests\fn_<x>.sqf` and list it in `description.ext`; drop the `compileScript` loop and `cigs_test_fnc_runAll` from `init.sqf`.
2. Replace the local `_check` / `_log` with `autotest_fnc_check` / `checkEqual` (`slotSwap`'s got/expected form) / `autotest_fnc_log`. Each suite file returns its tests; group its checks into tests.
3. `terrains` is a list, not a test: a test that logs the list (`autotest_fnc_log`) and ends with one check (e.g. `["listed the terrains", count _worlds > 0, count _worlds]`) - a test without checks counts as failed.
4. Replace `init.sqf`, `init3DEN.sqf` and `tools\autotest.ps1` with the template's. The `-autotest` cfg, the `uiNamespace` double-start guard and the `<AutoTest result>` check go away.
5. Keep the modset profiles (`all`, `rhs`, `3cb`, `factions`, ...); `.\tools\autotest.ps1 all` still covers them.
6. Settings the suites change (aiCigs chance/delay) go into the suite and get restored at its end.
