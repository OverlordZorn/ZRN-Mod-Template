/*
* Author: Zorn
* Checks the conditions of the next detectable step of every task on this machine.
*
* Arguments:
* 0: Which conditions: "server" or "client" <STRING>
*
* Return Value:
* Steps whose condition is true now: [[test id, step index], ...] <ARRAY>
*
* Example:
* "client" call mptest_fnc_taskSteps;
*
* Public: No
*/

params ["_where"];

private _done = [];
{
    private _id = _x;
    _y params ["_times"];
    private _steps = (_id call mptest_fnc_test) getOrDefault ["steps", []];

    // the first detectable step that isn't done
    private _index = -1;
    {
        if ( count _x > 1 && { (_times param [_forEachIndex, -1]) < 0 } ) exitWith { _index = _forEachIndex };
    } forEach _steps;
    if ( _index < 0 ) then { continue };

    (_steps select _index) params ["", "_machine", "_condition"];
    if ( _machine isNotEqualTo _where ) then { continue };

    // unscheduled: a condition can't be interrupted
    private _result = false;
    isNil { _result = [_times] call _condition };
    if ( !isNil "_result" && { _result isEqualTo true } ) then { _done pushBack [_id, _index] };
} forEach (missionNamespace getVariable ["mptest_taskState", createHashMap]);

_done
