/*
* Author: Zorn
* The example's feature under test: puts the flag up or down for everyone.
* setFlagAnimationPhase works only on the machine that runs it, so it needs remoteExec with a JIP id. Without the id a
* late joiner sees the wrong flag: the kind of mistake the scenario finds (X02, "late joiner").
*
* Arguments:
* 0: Phase, 0 is down and 1 is up <NUMBER>
*
* Return Value:
* None
*
* Example:
* [0] call mptest_fnc_setFlag;
*
* Public: No
*/

params [ ["_phase", 1, [0]] ];

[mptest_flag, _phase] remoteExec ["setFlagAnimationPhase", 0, "mptest_flagPhase"];
