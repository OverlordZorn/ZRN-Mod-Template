# Pitfalls seen in real runs

| Symptom | Cause | Fix |
|---|---|---|
| Game hangs at start, runner times out | A missing dependency shows a modal popup (e.g. RKSL for 3CB BAF) | Fix the launch profile's mod list. |
| A popup "Warning Message" mid-run, tests or screenshots missing | A config lookup failed in a modal way (e.g. `removeItems` on a CfgGlasses class -> No entry) | Fix the call; the popup blocks until clicked. |
| The mission starts 2-3 times in one session | hemtt opens it in the editor, and the autotest run is itself an Eden preview (`is3DENPreview` can't tell them apart) | Keep state in `uiNamespace`; report only the last finished pass. |
| The game sits on the debriefing for minutes | `endMission` waits for Continue | `debriefing = 0` in `description.ext` (template has it). |
| `Updating base class` lines fail the run | A class in the mod's config inherits from the wrong parent (often a preset for another mod) | Fix the inheritance; never filter the line out. |
| A test that "worked yesterday" now fails with old behaviour | The file-patching junction points at another worktree | See `shared-machine.md`. |
| False FAILED with errors you never wrote | Another game ran at the same time; the runner read its RPT | One game at a time, see `shared-machine.md`. |
| Very slow terrain init, timeouts | GPU shared with a local LLM or a second game | Wait for a free GPU, see `shared-machine.md`. |
| Informational counts vary between runs (e.g. "N units without items") | Randomised loadouts in some mods | Log them (`autotest_fnc_log`), don't check them. |
| `git status` shows `mission.sqm` and `script_version.hpp` changed after a run | The game re-saves `mission.sqm` (Category1 -> Category0); hemtt bumps BUILD | Discard the `mission.sqm` change. Handle BUILD as the shared rules say. |
