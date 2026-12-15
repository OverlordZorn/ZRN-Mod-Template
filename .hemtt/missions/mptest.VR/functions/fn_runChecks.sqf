/*
* Author: Zorn
* The checks every machine can do alone, at the start (scheduled). A line "<check> | <value>" per check:
* the report compares the line "versions" of all machines and reports a difference as a conflict.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* [] spawn mptest_fnc_runChecks;
*
* Public: No
*/

if ( !canSuspend ) exitWith {};

// the session id comes from the server, the unit a moment after the mission start
waitUntil { uiSleep 0.5; !isNil "mptest_session" && { !hasInterface || { !isNull player } } };
uiSleep 2;

// CHANGE: the versions of your mod and of what it needs, from CfgPatches, e.g. "mymod_main"
private _versions = ["A3_Characters_F", "cba_main"] apply {
    format ["%1 %2", _x, ["missing", getText (configFile >> "CfgPatches" >> _x >> "versionStr")] select (isClass (configFile >> "CfgPatches" >> _x))]
};
["E01", "PASS", format ["versions | %1", _versions joinString ", "]] call mptest_fnc_log;

private _ok = !isNil "mptest_flag" && { !isNull mptest_flag };
["E01", ["FAIL", "PASS"] select _ok, format ["flag exists | %1", _ok]] call mptest_fnc_log;

mptest_checksDone = true;
