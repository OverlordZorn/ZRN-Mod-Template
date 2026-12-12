---
name: arma3-autotest
description: Write, run and read automated in-game tests for an Arma 3 mod built with HEMTT - the autotest mission (.hemtt\missions\autotest.VR) with its autotest_fnc_* framework, the 'autotest' launch profile that starts the preview and quits the game by itself, and tools\autotest.ps1, which gives a PASS/FAILED verdict from the RPT. Use when adding or changing tests, running them to verify a change in game, adding the setup to a mod, or migrating a mod's own test setup (ZEIC self test, CIGS autotest) to it. Also covers launching Arma safely on a machine shared with other sessions, worktrees or a local LLM, and screenshot (*shots.VR) missions.
---

# Arma 3 autotest

One shared way to test a mod in the real game without anyone touching it: build, launch, run every suite, quit, verdict.

## The pieces

| Piece | Where | What it does |
|---|---|---|
| Launch profile | `.hemtt\launch.toml` `[autotest]` | Only `mission = "autotest.VR"`. Chained last: `hemtt launch default autotest`. |
| Mission | `.hemtt\missions\autotest.VR\` | `init3DEN.sqf` starts the preview after 3 s; `init.sqf` runs the suites and ends the mission; `init3DEN.sqf` then closes the editor and the game quits. `debriefing = 0`. |
| Framework | `autotest.VR\autotest\fn_*.sqf` | `autotest_fnc_check`, `checkEqual`, `skip`, `waitFor`, `log`, `banner`, `runAll`. Shared through the template - never edit per mod. |
| Suites | `autotest.VR\tests\fn_<name>.sqf` | The mod's tests, one file per feature, listed in `description.ext` >> `CfgFunctions` >> `autotest_suite`. Run in that order. |
| Runner | `tools\autotest.ps1` | Launches, waits (timeout), finds this run's RPT, prints only what matters, exit code 0/1. |

Tests live **only in the mission**. Nothing test-related ships in the mod: no dev flags, no test functions in addons. The mission reaches the mod through its global functions and variables; it can `#include` the mod's headers by PBO path for macros.

The template (ZRN-Mod-Template) carries all of it; synced mods get it with the template sync. The mission, framework and runner come from the template - only `tests\` and the suite list in `description.ext` are per mod.

## Before you launch

Arma is one shared slot on the machine. Read `references/shared-machine.md` before the first run of a session. In short:
- One game at a time. Another `arma3_x64` running: the user's game -> ask, never close it; another session's -> wait. If a supervisor session hands out slots, ask it.
- Wait until the GPU is free (`ollama ps` empty); never unload the local model for a test.
- Wait in the background with a random delay and a second check, or several waiting sessions start together and read each other's RPTs.
- No `-Quick` when other worktrees may have launched: the file-patching junction may point at another checkout.
- Warn the user right before suites that need window focus or the mouse.
- Asset-only changes get no Arma run (`hemtt check` + CI).

## Running tests

Run from the repo root (PowerShell):

```powershell
.\tools\autotest.ps1                 # default modset
.\tools\autotest.ps1 rhs             # another modset (launch profile)
.\tools\autotest.ps1 -Quick          # no rebuild (hemtt launch -Q)
.\tools\autotest.ps1 -Full           # the lines of passed tests too
.\tools\autotest.ps1 -Rpt last       # don't launch: read the newest RPT again
.\tools\autotest.ps1 default -Suite barrel,cough   # only these suites (names from description.ext >> autotest_suite)
.\tools\autotest.ps1 default -WaitMinutes 120     # wait for a free slot (no game, no Ollama model) instead of refusing
```

The template runner (since the shared-machine PR) refuses while Arma runs or an Ollama model is loaded, waits with `-WaitMinutes` (random delay + second check built in; `-NoGpuCheck` skips Ollama), builds instead of `-Quick` when the junction points at another checkout, and reads the RPT matching its own game's start time. A mod on an older template sync lacks this: use the wait loop from `references/shared-machine.md`.

- **Run only the relevant suites while working, all of them before a PR.** During a feature, use `-Suite` with the suites that test it (and the ones it could break); full runs with the big suites take many minutes. Before opening or updating a PR, run without `-Suite` - a partial PASSED is not a PASSED for the PR. The big modset (heavy mod packs, 15-27 min load) only when the change touches presets, compats or class inheritance; the table is in `references/shared-machine.md`.
- A `-Suite` run says so: the verdict reads `Verdict: PASSED (PARTIAL: only cough) - ...` in yellow (FAILED stays red), the RPT's INIT line starts with `PARTIAL run:` and the DONE line ends with `- partial: <suites>`. Test ids stay the same as in a full run (T09.01 is still T09.01). An unknown suite name stops the runner before the launch and lists the suites.
- How it works: the runner writes the names to the mission's `suites.txt` (gitignored), `init.sqf` reads it and passes it to `autotest_fnc_runAll`, and the runner deletes the file after the run (also on Ctrl+C, and before any run without `-Suite`). A manual `hemtt launch default autotest` therefore runs all suites.
- Always use the runner to get a verdict - don't read the RPT by hand. The last line is `Verdict: PASSED` or `Verdict: FAILED`; exit code 0/1. Script errors count: the runner puts each one on the test that was running and fails that test.
- A run takes the build plus about 30 s game start on VR. Run it in the background and wait for it; don't poll.
- The runner refuses to start while Arma runs - see "Before you launch" for what to do then.
- A strange result (hang, popup, old behaviour, false FAILED): `references/pitfalls.md`.
- After a run, discard the game's re-save of `mission.sqm`; don't commit it.
- `hemtt launch` (and so the runner) bumps BUILD in `addons\main\script_version.hpp`. Handle it as the shared rules say (commit on `main`, never in a PR branch, never revert).
- To watch a run: `hemtt launch default autotest` and look. To keep the game open after the run, from the debug console: `uiNamespace setVariable ["autotest_keepOpen", true];`
- To run suites again in a running game (debug console): `[] spawn autotest_fnc_runAll;` or `[["queue", "dialog"]] spawn autotest_fnc_runAll;`

Reading the output: see `references/framework.md` ("Output"). Every line is headed by its test id (`[ T2.03    ]`); the test is the 3rd entry of the 2nd suite in `description.ext`.

## Writing tests

Read `references/writing-tests.md` before writing a suite. A suite file returns its tests; each test holds checks:

```sqf
// tests\fn_queue.sqf  (autotest_helper_fnc_spawn: the mod's own test-area helper, see writing-tests.md)
[
    ["Fill through the processing queue", {
        params ["_ctx"];
        private _houses = [];
        for "_i" from 0 to 4 do { _houses pushBack (["Land_i_House_Small_03_V1_F", 20 + _i] call autotest_helper_fnc_spawn) };
        _ctx set ["houses", _houses];
        [_houses, "mil"] call ZEIC_fnc_interiorFill_start;

        private _done = [{ ZEIC_queue isEqualTo [] }, 30] call autotest_fnc_waitFor;
        ["queue finished within 30 s", _done] call autotest_fnc_check;
        ["all houses furnished", { !isNull (_x getVariable ["ZEIC_furnished", objNull]) } count _houses, 5] call autotest_fnc_checkEqual;
    }, 60],

    ["Furnished houses are not filled again", {
        params ["_ctx"];
        ...uses _ctx get "houses"...
    }]
]
```

- Ids are numbered by order (`T<suite>.<test>`). Add new tests at the end of their suite, new suites at the end of the list - never insert in between, or the ids of everything after shift.
- `checkEqual` for values (the failure shows got/expected), `check` for conditions (pass the value as detail).
- `skip` when a mod, DLC or terrain the test needs is missing - never let it pass silently or fail.
- Every wait goes through `autotest_fnc_waitFor` with a timeout; give long tests their own timeout (3rd entry).
- Leave the game as you found it: restore settings, delete spawned objects (unless the suite is meant for inspection).
- No screenshots in the autotest: they go into a separate `<subject>shots.VR` mission run on demand. Use the `arma3-screenshots` skill.
- A test that needs window focus or moves the mouse goes into its own suite, so other runs can leave it out.

## Adding the setup to a mod

1. Template-based mod: sync from ZRN-Mod-Template (mission, framework, runner, `[autotest]` profile). Otherwise copy those four from the template.
2. Replace `tests\fn_example.sqf` with the mod's suites and list them in `description.ext`.
3. Add modset profiles to `launch.toml` if the tests need other mods (each one `extends` a base with CBA).
4. Run `.\tools\autotest.ps1` and get `Verdict: PASSED`.

A second test environment (e.g. Altis for stress tests on a real terrain): see `references/writing-tests.md` ("More than one mission").

Migrating an existing setup (ZEIC's in-mod self test, CIGS's `-autotest` runner): `references/migration.md`.

## How the unattended launch works

`references/unattended-launch.md` - the verified chain (preview start, quit via the main menu) and the dead ends. Read it before changing `init3DEN.sqf` or `init.sqf`.
