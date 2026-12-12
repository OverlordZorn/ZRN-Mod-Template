# A runner for large or sorted runs

For a handful of pictures, `hemtt launch default <subject>shots` and reading the RPT is enough. Write a PowerShell runner (reference: `tools\headgear-faces.ps1` in Immersive Cigs, ~350 lines) when the run has hundreds of pictures, needs a second session, or the pictures should be scored and sorted.

## What the runner does, in order

1. **Refuse if Arma runs** (`Get-Process arma3_x64`) - plus the shared-machine checks of `arma3-autotest` (Ollama, other sessions).
2. **Find the Screenshots folders**: `Documents\Arma 3\Screenshots\<folder>` and every `Documents\Arma 3 - Other Profiles\*\Screenshots\<folder>` (the game saves to the active profile). Remove pictures of an earlier run there; warn if the Screenshots folder is above ~150 MB (cap 250 MB).
3. **Make a run folder** `tools\<subject>\<yyyy-MM-dd_HHmm>_<profiles>\` (gitignored), write `profiles.txt` into it.
4. **Launch** `hemtt launch <profiles> <subject>shots` (`Start-Process`), note the start time, wait up to 3 min for `arma3_x64` to appear.
5. **While the game runs**, every few seconds move finished pictures into the run folder. A picture still being written is locked: `Move-Item -ErrorAction Stop` in a `try`, skip it, try again next round. Deadline (e.g. 60 min) -> `Stop-Process` and say so.
6. **After the game quits**: move the rest, read the RPT whose `LastWriteTime` is after the start (`%LOCALAPPDATA%\Arma 3\arma3_x64_*.rpt`), keep only the mission's tagged lines.
7. **Verdicts**: no pictures at all -> "HDR below 16 or -profiles?"; `done|false` with `ERROR|screenshot failed` -> the session cap hit, print the `-Resume` command.
8. **Analyse** (optional) and write a review page.

## Resume past the ~10 GB session cap

The game stops saving after about 10 GB in one session (~590 pictures at 3440 px). The mission reads a skip count:

```sqf
private _skip = 0;
if ( fileExists "skip.txt" ) then { _skip = parseNumber loadFile "skip.txt"; };
{ if ( _forEachIndex < _skip ) then { continue }; ... } forEach _order;
```

`-Resume <run folder>` counts the subjects already in the folder, writes that number to `.hemtt\missions\<subject>shots.VR\skip.txt` (gitignored), launches the same profiles again, and deletes `skip.txt` afterwards. The order must be deterministic (config order of the same modset). Baseline pictures of the first session stay.

## Scoring pictures (headgear-faces.ps1)

- Take each subject twice with exactly one difference (cigarette on / off), everything else frozen. The changed pixels in a fixed square (the mouth on the baseline) tell whether the difference is visible.
- Load PNGs with `System.Drawing` (`Add-Type` C# with `LockBits` for speed); compare against the baseline pair to set the square and thresholds.
- `-Analyze <run>` re-scores an existing run with other thresholds, without Arma.
- Write `index.html` from a template: one card per subject with both pictures and the score, a tick per card, and a button that writes the result (here: the CfgWeapons config). Results are hints; the user decides.

## Looking at the pictures yourself

- The Read tool shows a PNG; read a few representative ones, not hundreds. For many, sort by score first and read the borderline cases.
- A local vision model, if one is set up, can pre-sort large sets; check its verdicts before acting on them.
- Show the user the ones that matter with SendUserFile (or a contact sheet / review page for many).
