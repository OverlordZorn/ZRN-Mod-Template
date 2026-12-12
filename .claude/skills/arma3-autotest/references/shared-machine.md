# Running on a shared machine (learned on CIGS, 2026-12)

Several Claude sessions, worktrees and a local LLM share one PC and one GPU. Arma is the scarce resource: only one game at a time.

## Before every run
1. **Arma already running?** `Get-Process arma3_x64`. If it is the user's own game, don't close it: ask. If it is another session's run, wait.
2. **Another session coordinating?** If a supervisor session hands out Arma slots (check `list_sessions`), ask it for the slot and report back when the run ends.
3. **GPU free?** A loaded local model (Ollama: `ollama ps` lists it) takes most of the VRAM; Arma next to it crawls (ACE terrain init on VR took 160 s, runs hit the timeout). Wait until `ollama ps` is empty. Never `ollama stop` the model to make room: its work comes first.
4. **Window focus needed?** Tests that move the real mouse (`setMousePosition`) or depend on what is on screen fail when the user alt-tabs away. Tell the user right before such a run, so they can pause for a minute. Keep those tests in their own suite and leave that suite out of runs that don't touch its code.

## The wait loop
The template runner does this itself: `.\tools\autotest.ps1 default -WaitMinutes 120` (run it in the background). The loop below is for mods whose runner is older, and for hand-rolled launches (shots missions).

Several sessions waiting for the same "free" signal all start in the same second (three games at once). Add a random delay and check again before launching. Run it in the background:

```powershell
function Test-ArmaBusy {
    if (Get-Process arma3_x64 -ErrorAction SilentlyContinue) { return $true }
    if (Get-Command ollama -ErrorAction SilentlyContinue) {
        if (@(ollama ps | Select-Object -Skip 1 | Where-Object { $_.Trim() }).Count -gt 0) { return $true }
    }
    $false
}
while ($true) {
    if (-not (Test-ArmaBusy)) {
        Start-Sleep -Seconds (Get-Random -Minimum 5 -Maximum 45)
        if (-not (Test-ArmaBusy)) { break }
    }
    Start-Sleep -Seconds 30
}
.\tools\autotest.ps1 default -Suite cough
```

Why it matters: the runner reads the newest RPT written after its start. Two games at once means it may read the other session's RPT and report a false FAILED (or PASSED).

## Waiting on the game, not on hemtt
`hemtt launch` sometimes returns while the game still runs, sometimes only after it quit. Wait on the `arma3_x64` process (its PID) with a deadline, and kill it at the deadline, or a hung game stays open all night. The runner does this; a hand-rolled launch (e.g. a shots mission) must too.

## Worktrees and the file-patching junction
`hemtt launch` points the file-patching junction (`<Arma 3 dir>\<prefix>\<mod>`, e.g. `...\Arma 3\zrn\cigs`) at the checkout that launched last. `-Quick` (`hemtt launch -Q`) doesn't reset it: the game then loads config from your PBOs but scripts from another worktree, and the tests show old behaviour.
- Never use `-Quick` when other sessions or worktrees may have launched since your last build.
- Results look like old code? Check `(Get-Item '<Arma 3 dir>\<prefix>\<mod>').Target`.

## Which run, when
| Situation | Run |
|---|---|
| Asset-only change (textures, models, stringtable) | No Arma run: `hemtt check` + CI. Batch the visual review into one shots run later. |
| Working on a feature | `-Suite` with the suites it touches and the ones it could break, on the default modset. |
| Before opening or updating a PR | All suites, no `-Suite`. A yellow `PASSED (PARTIAL ...)` is never a PR verdict. |
| PR touches presets, faction/mod compat, class inheritance | All suites on the big modset (e.g. `all`) - it can take 15-27 min just to load; the runner's timeout counts from launch. |
| Narrowing down a failure | Single mod profiles. |
| Focus-dependent suites (mouse, screen) | Only when their code changes, once before merge, user warned. |
