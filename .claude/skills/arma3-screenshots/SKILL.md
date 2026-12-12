---
name: arma3-screenshots
description: Take screenshots in Arma 3 automatically, with no one at the game - a separate <subject>shots.VR mission (HEMTT launch profile, chained last) that sets up a scene, points a scripted camera at it, saves PNGs with the screenshot command and quits by itself, plus optional PowerShell runners that move, sort and score the pictures. Use when a feature needs pictures to review (new brand/texture/model, a vending machine, lighters, headgear faces), when adding or changing a *shots.VR mission, when pictures come out blurry, show the previous view, are missing or stop mid-run, or when building a runner that compares pictures. Built from Immersive Cigs (brandshots, lightershots, vendingshots, headgear).
---

# Arma 3 screenshots, unattended

Pictures are review material, not tests: nothing can fail on them. They get their own mission, run on demand, never inside `autotest.VR` (23 shots cost every full test run 2.3 min). Anything that *can* fail (config entries, geometry, `worldToScreen` of memory points) stays a check in the autotest (skill `arma3-autotest`).

Reference missions in Immersive Cigs (`.hemtt\missions\`):

| Mission | Shows | Pattern worth copying |
|---|---|---|
| `brandshots.VR` | a cigarette on a face, every burn stage, side, lit, pack on the ground | face camera from `eyeDirection`, `enableSimulation false`, a known-good reference brand in the list |
| `lightershots.VR` | a row of small ground objects + close-ups | a camera table `[file, back, side, up]`, one camera moved with `camSetPos` |
| `vendingshots.VR` | a large model from many angles, every colour x weathering, the mod's own close-up dialog | model-relative camera (`modelToWorld`), memory points as targets, magenta marker spheres, waits for server init |
| `headgear.VR` + `tools\headgear-faces.ps1` | ~600 pictures, one per headgear model, with/without cigarette | a runner that moves pictures out during the run, `-Resume` via `skip.txt`, pixel scoring, a review page |

## Workflow: a new shots mission

1. **Copy the template** `assets\subjectshots.VR\` from this skill to `.hemtt\missions\<subject>shots.VR\` and replace `subjectshots` / `SUBJECT` in all files (prefix, flags, folder). `mission.sqm` is a bare VR with one civilian player - keep it.
2. **Launch profile** in `.hemtt\launch.toml`, only the mission, with a comment how to run it and where the pictures go:
   ```toml
   # Lighter shots: ... and quits by itself. Chain it last:  hemtt launch default lightershots
   # The pictures go to <profile>\Screenshots\cigs_lighters.
   [lightershots]
   mission = "lightershots.VR"
   ```
3. **Write the scene** in `init.sqf` between "scene" and "done" (camera recipes: `references/camera.md`). Every picture goes through the `_fnc_shot` helper - never call `screenshot` bare.
4. **Lint** the SQF with a3ref `lint_sqf`, then `hemtt check`.
5. **Run** (shared-machine rules from `arma3-autotest` first: one Arma at a time, `ollama ps` empty, tell the user Arma starts). In the background:
   ```powershell
   hemtt launch default lightershots
   ```
   Wait on the `arma3_x64` process with a deadline, not on hemtt. A shots mission with its own camera works with the game alt-tabbed; anything with input or a dialog under the mouse needs focus - warn the user.
6. **Check the RPT** for `[<tag>][<subject>shots]` lines: one `shot|<name>|true` per picture, `done|true` at the end, no `ERROR|`. A missing `done` = script error or a modal popup (see pitfalls).
7. **Look at the pictures** - read the PNGs with the Read tool (they are in `Documents\Arma 3 - Other Profiles\<profile>\Screenshots\<folder>\` or `Documents\Arma 3\Screenshots\<folder>\`). Check each one for: subject in frame, sharp, not the previous view, textures loaded (no grey/low-res), lighting usable. Report findings per picture; send the important ones to the user with SendUserFile.
8. After the run: discard the game's re-save of `mission.sqm`, handle the BUILD bump as the repo rules say.

## The mission skeleton (what the template already does)

- `init3DEN.sqf` starts the preview 3 s after the editor is up (once per session, flag in `uiNamespace`), and after the preview ends with the `done` flag set closes the editor and quits through the main menu (`BIS_fnc_shutdown`). Same chain as the autotest - details and dead ends in `arma3-autotest` `references/unattended-launch.md`. `<subject>_keepOpen` in `uiNamespace` keeps the game open for a look around.
- `description.ext`: `debriefing = 0` (else `endMission` waits on the debriefing), `enableDebugConsole = 1`.
- `init.sqf`: `if !(hasInterface) exitWith {}`; wait for `cba_settings_ready` when CBA is loaded; fixed date, no fog/overcast, `forceWeatherChange`; `showCinemaBorder false; cameraEffectEnableHUD false`; at the end `["done", "true"]` log, `uiNamespace setVariable ["<subject>_done", true]`, `endMission "END1"`, `uiSleep 10; forceEnd`.
- Log every step as `diag_log text "[tag][subject] a|b|c"` - one greppable, pipe-separated line, so a runner can parse it.

## Timing (measured, don't pad it)

- `uiSleep 0.6` before `screenshot`: after `camCommit 0` the motion blur needs a moment.
- After `screenshot`, wait 2 frames (`diag_frameNo > _frame + 2`): the file is written from a later frame; changing the scene earlier puts the next view into the picture.
- About 1 s where textures stream in: after `camCreate`, after a big jump, after `setObjectTexture`/`addGoggles`/`addHeadgear` (headgear: 1.5 s for the model). 0.3 s is enough after only a small item goes on or off.
- 2 s per shot was already too slow for the user. Start at these values and raise a single wait only when a picture shows blur, grey textures or the previous view.

## Hard limits of the `screenshot` command

- **Silent failure** (returns `false` or saves nothing) with HDR quality below 16 (medium) or the `-profiles` start parameter. No pictures at all -> check these two first.
- Only the 3D scene: **no UI** - no inventory, arsenal, dialogs, hint, systemChat, cursor. A dialog with its own camera (vendingshots `model_*_closeup`) gives you its 3D view only. Mark UI anchors in 3D instead (magenta `Sign_Sphere10cm_F` at the memory point).
- Some post-process effects are left out (ColorInversion, FilmGrain, ColorCorrections).
- Resolution = window size x sampling (3440 px wide window -> 3440 px PNG). PNG only.
- The Screenshots folder is capped at **250 MB** (`maxScreenShotFolderSizeMB = 2000;` at the end of the `.Arma3Profile` raises it), and the game stops saving after **about 10 GB in one session**. Large runs: a runner moves the pictures out while the game runs, and resumes in a second session - `references/runner.md`.
- Path relative to `<profile>\Screenshots\`, must end in `.png`. Write the backslash as `toString [92]` so no tool reads it as an escape: `#define FOLDER ("cigs_brands" + toString [92])`.
- First person: worn items are usually out of view - use a scripted camera.

## Scene rules

- A plain, still subject: `removeAllWeapons`, `removeHeadgear`, `removeGoggles`, unlink HMD, fixed face (`setFace "WhiteHead_02"`), `switchMove "AmovPercMstpSnonWnonDnon"` (unarmed idle keeps the head forward), then `enableSimulation false` while shooting so pictures differ only where you changed something. Turn simulation back on for anything that has to run (smoking loop, animations).
- Fixed light: `setDate [2035, 6, 21, 12, 0]` (noon) or 13:00 for ground objects; same date in every run so pictures compare.
- Work 20-60 m away from the player on the VR ground, so the player model is not in the shot.
- Put a **known-good reference** into every run (brandshots: Morley) so a bad picture can be told from a bad setup.
- Clean up between subjects (`deleteVehicle`, `removeItem` in a `while` loop for CfgGlasses items - `removeItems` throws a modal "No entry" popup on them) so the next picture does not show leftovers.
- Wait for the mod's own init before shooting (`waitUntil { _obj getVariable ["..._initServer", false] || diag_tickTime > _until }`) - always with a timeout.
- Name files `<subject>_<view>[_<variant>]` so they sort and a list of them reads as a checklist.

## Pitfalls

| Symptom | Cause | Fix |
|---|---|---|
| No pictures, RPT says `shot|x|true` or `false` | HDR < 16 or `-profiles` | Video settings HDR medium+, launch without `-profiles` |
| Picture shows the previous view | Scene changed before the file was written | The 2-frame wait after `screenshot` |
| Blurry picture | Shot right after `camCommit 0` | `uiSleep 0.6` before the shot |
| Grey / low-res textures | Textures still streaming | ~1 s after camCreate or a look change |
| Pictures stop mid-run, `screenshot failed` | 250 MB folder cap or ~10 GB session cap | Move pictures out during the run, `-Resume` (`references/runner.md`) |
| Game stuck, some pictures missing | Modal "Warning Message" (e.g. `removeItems` on CfgGlasses) | Fix the call; it blocks until clicked |
| Head turned away in face shots | Idle animation turns the head | Aim from `eyeDirection`, not `getDir`; freeze the unit |
| Game stays on the debriefing | `debriefing` not 0 | `debriefing = 0` in `description.ext` |
| Mission starts twice | Eden preview re-runs `init3DEN.sqf` | Flags in `uiNamespace` (template does it) |

## When to run

- New textures/models: the PR gets `hemtt check` + CI only; one combined shots run on `main` after a batch of asset PRs reviews them all.
- A model or texture change on a feature with its own shots mission (vending, lighters): run that mission and look before the PR.
- Hundreds of pictures to sort (every headgear of a modset): a runner with scoring and a review page - `references/runner.md`.
