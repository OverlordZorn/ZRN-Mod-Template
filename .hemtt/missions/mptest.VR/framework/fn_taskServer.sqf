/*
* Author: Zorn
* The state of the player tasks, kept by the server and the same for everyone, also for players joining later:
*   mptest_taskState - hash map: test id -> [when each step was detected (-1: not yet), answers, state]
*     answers: [[machine, player name, "PASS"/"FAIL"/"SKIP", stringtable key of the answer], ...], the latest per machine
*     state:   "CREATED", "SUCCEEDED", "FAILED" or "CANCELED"
* Checks the server's step conditions once a second. A step is only looked at once the detected steps before it are done.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* [] spawn mptest_fnc_taskServer;
*
* Public: No
*/

if ( !isServer || { !canSuspend } || { !isNil "mptest_taskState" } ) exitWith {};

private _state = createHashMap;
{
    if !( _x getOrDefault ["task", true] ) then { continue };
    _state set [_x get "id", [(_x get "steps") apply { -1 }, [], "CREATED"]];
} forEach (call mptest_fnc_test);
missionNamespace setVariable ["mptest_taskState", _state, true];

while { true } do {
    uiSleep 1;
    {
        ["step", _x select 0, _x select 1, "server"] call mptest_fnc_taskReport;
    } forEach ("server" call mptest_fnc_taskSteps);
};
