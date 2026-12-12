# Screenshots: a separate shots mission, not the autotest

Pictures are review material, not checks: nothing can fail on them. Keep them out of `autotest.VR`, or every run waits for them (CIGS: 23 shots cost 2.3 min per full run). Things that can fail (config entries, geometry, `worldToScreen` of memory points) stay in the autotest as checks.

Everything about shots missions - the template mission, launch profile, camera recipes, the 0.6 s + 2 frames timing, the `screenshot` limits (HDR >= 16, no `-profiles`, no UI, 250 MB / ~10 GB caps), runners that move and score pictures - is in the skill **`arma3-screenshots`**. Load it before writing or running one.
