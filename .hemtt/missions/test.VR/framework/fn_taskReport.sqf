/*
* Author: Zorn
* Takes a detected step or a player's answer into the state of the tasks (server) and publishes it.
* A test is
*   FAILED     as soon as one player's latest answer is "doesn't work" - also when the game detected every step,
*   SUCCEEDED  when every detectable step is done and, if it asks the players, enough of them said it works,
*   CANCELED   when all answers are "skip",
*   CREATED    otherwise.
* Logs who decided: the game (status PASS, "steps | ...") or players (MARK lines, mptest_fnc_mark).
*
* Arguments:
* 0: "step" or "answer" <STRING>
* 1: Test id <STRING>
* 2: Step index <NUMBER>, or the answer [machine, player name, result, stringtable key] <ARRAY>
* 3: Who detected the step <STRING> (default: "")
*
* Return Value:
* None
*
* Example:
* ["step", "R05", 0, "server"] call mptest_fnc_taskReport;
*
* Public: No
*/

params ["_kind", "_id", "_value", ["_by", ""]];

if ( !isServer || { isNil "mptest_taskState" } || { !(_id in mptest_taskState) } ) exitWith {};

// answers and steps come from several machines: one after the other
isNil {
    (mptest_taskState get _id) params ["_times", "_answers", "_old"];
    private _test = _id call mptest_fnc_test;
    private _steps = _test get "steps";
    private _fnc_allSteps = {
        private _open = 0;
        { if ( count _x > 1 && { (_times select _forEachIndex) < 0 } ) then { _open = _open + 1 } } forEach _steps;
        _open == 0
    };
    private _changed = true;

    if ( _kind isEqualTo "step" ) then {
        if ( (_times param [_value, 0]) >= 0 ) exitWith { _changed = false };
        _times set [_value, serverTime max 0];
        [_id, "INFO", format ["step %1 | detected by %2", _value + 1, _by]] call mptest_fnc_log;
        if ( call _fnc_allSteps ) then {
            [_id, "PASS", format ["steps | the game detected all %1 steps it can check", { count _x > 1 } count _steps]] call mptest_fnc_log;
        };
    } else {
        _value params ["_machine"];
        private _index = _answers findIf { (_x select 0) isEqualTo _machine };
        if ( _index != -1 ) then { _answers deleteAt _index };
        _answers pushBack _value;
    };
    if !( _changed ) exitWith {};

    private _results = _answers apply { _x select 2 };
    private _asks = (_test getOrDefault ["answers", []]) isNotEqualTo [];
    private _needed = ((_test getOrDefault ["reports", 1]) min count (allPlayers - entities "HeadlessClient_F")) max 1;
    private _works = { _x isEqualTo "PASS" } count _results;
    private _new = call {
        if ( "FAIL" in _results ) exitWith { "FAILED" };
        if ( call _fnc_allSteps && { !_asks || { _works >= _needed } } ) exitWith { "SUCCEEDED" };
        if ( _results isNotEqualTo [] && { _works == 0 } ) exitWith { "CANCELED" };
        "CREATED"
    };

    mptest_taskState set [_id, [_times, _answers, _new]];
    publicVariable "mptest_taskState";

    if ( _new isNotEqualTo _old ) then {
        private _source = ["players", "game"] select (_results isEqualTo []);
        if ( _new isEqualTo "SUCCEEDED" && { _asks } && { _steps findIf { count _x > 1 } != -1 } ) then { _source = "game and players" };
        [_id, "INFO", format ["task | %1 -> %2, decided by: %3, answers %4", _old, _new, _source, _answers apply { [_x select 1, _x select 2] }]] call mptest_fnc_log;
    };
};
