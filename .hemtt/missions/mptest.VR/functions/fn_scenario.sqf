/*
* Author: Zorn
* The unattended scenario with two clients (dedicated server, scheduled). Runs only with a file scenario.txt in the
* mission (tools\mptest-local.ps1). The server leads:
* - "START client1" / "START client2" and "DONE" in its RPT tell the runner what to do; "STOP client2" lets a client leave
*   on purpose,
* - _fnc_ask lets a client do one step (mptest_fnc_scenarioClient) and waits for the answer, always with a time limit,
* - results go to the log under the ids of the player tests, starting with "2P".
* Keep the order: empty server, client 1, change something, client 2 joins late. The third step finds the JIP bugs.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* [] spawn mptest_fnc_scenario;
*
* Public: No
*/

// seconds without players before the first client starts
#define EMPTY_TIME 20
#define JOIN_TIMEOUT 420

if ( !isServer || { !canSuspend } ) exitWith {};

// words from tools\mptest-local.ps1 -Options: switches for extra parts of the scenario
mptest_options = (loadFile "scenario.txt") splitString toString [10, 13];

private _fnc_runner = { diag_log text ("[MPTEST_RUNNER] " + _this) };

private _fnc_check = {
    params ["_test", "_ok", "_details"];
    [_test, ["FAIL", "PASS"] select _ok, "2P " + _details] call mptest_fnc_log;
};

private _fnc_waitFor = {
    params ["_condition", "_timeout"];
    private _end = diag_tickTime + _timeout;
    waitUntil { uiSleep 0.25; (call _condition) || { diag_tickTime > _end } };
    call _condition
};

private _fnc_players = { allPlayers - entities "HeadlessClient_F" };

// one step on a client, returns its answer ([] when none came)
mptest_askCount = 0;
private _fnc_ask = {
    params ["_unit", "_action", ["_arguments", []], ["_timeout", 30]];
    mptest_askCount = mptest_askCount + 1;
    private _key = format ["mptest_answer_%1", mptest_askCount];
    [_key, _action, _arguments] remoteExec ["mptest_fnc_scenarioClient", _unit];
    [{ !isNil { missionNamespace getVariable _key } }, _timeout] call _fnc_waitFor;
    private _answer = missionNamespace getVariable [_key, []];
    if ( _answer isEqualTo [] ) then { ["E01", false, format ["client answer | nothing for '%1' within %2 s", _action, _timeout]] call _fnc_check };
    _answer
};

// wait for the client's own signal (initPlayerLocal.sqf), never for a fixed time after the join
private _fnc_clientUp = {
    params ["_unit"];
    [{ _unit getVariable ["mptest_clientUp", false] }, 180] call _fnc_waitFor
};

// ---------------------------------------------------------------- empty server
uiSleep EMPTY_TIME;
["E01", (call _fnc_players) isEqualTo [], format ["empty server | %1 players after %2 s", count (call _fnc_players), EMPTY_TIME]] call _fnc_check;
"EMPTY checked" call _fnc_runner;

// ---------------------------------------------------------------- client 1
"START client1" call _fnc_runner;
if !( [{ count (call _fnc_players) >= 1 }, JOIN_TIMEOUT] call _fnc_waitFor ) exitWith {
    ["E01", false, format ["first client joined | not within %1 s", JOIN_TIMEOUT]] call _fnc_check;
    "DONE" call _fnc_runner;
};
private _player1 = (call _fnc_players) select 0;
[_player1] call _fnc_clientUp;
([_player1, "ready", [], 90] call _fnc_ask) params [["_checks1", false], ["_jip1", false], ["_fps1", 0]];
["E01", _checks1, format ["client 1 ready | start checks done %1, %2 fps", _checks1, _fps1]] call _fnc_check;

// change something while only client 1 is there: that is what the late joiner has to see
[0] call mptest_fnc_setFlag;
uiSleep 2;
private _flag1 = ([_player1, "flag"] call _fnc_ask) param [0, -1];
["X02", _flag1 < 0.1, format ["flag down on client 1 | phase %1", _flag1]] call _fnc_check;

// ---------------------------------------------------------------- client 2 joins in progress
"START client2" call _fnc_runner;
if !( [{ count (call _fnc_players) >= 2 }, JOIN_TIMEOUT] call _fnc_waitFor ) exitWith {
    ["E01", false, format ["second client joined | not within %1 s", JOIN_TIMEOUT]] call _fnc_check;
    "DONE" call _fnc_runner;
};
private _player2 = ((call _fnc_players) - [_player1]) select 0;
[_player2] call _fnc_clientUp;
([_player2, "ready", [], 90] call _fnc_ask) params [["_checks2", false], ["_jip2", false], ["_fps2", 0]];
["E01", _checks2 && _jip2, format ["client 2 ready | start checks done %1, joined in progress %2, %3 fps", _checks2, _jip2, _fps2]] call _fnc_check;

private _flag2 = ([_player2, "flag"] call _fnc_ask) param [0, -1];
["X02", _flag2 >= 0 && { _flag2 < 0.1 }, format ["late joiner sees the flag down | phase %1", _flag2]] call _fnc_check;

// ---------------------------------------------------------------- both clients: a detected step and an answer reach everyone
[_player1, "teleport", [getPosATL mptest_flag vectorAdd [1, 1, 0]]] call _fnc_ask;
[_player2, "answerTask", ["X02", "works"]] call _fnc_ask;
uiSleep 4;
{
    _x params ["_name", "_unit"];
    private _tasks = createHashMapFromArray (([_unit, "tasks"] call _fnc_ask) param [0, []]);
    ["X01", (_tasks getOrDefault ["X01", ""]) isEqualTo "SUCCEEDED", format ["detected step reaches %1 | X01 %2", _name, _tasks getOrDefault ["X01", "?"]]] call _fnc_check;
    // two players have to answer X02, one did: still open. The player's current task is "ASSIGNED"
    ["X02", (_tasks getOrDefault ["X02", ""]) in ["CREATED", "ASSIGNED"], format ["one answer of two on %1 | X02 %2", _name, _tasks getOrDefault ["X02", "?"]]] call _fnc_check;
} forEach [["client 1", _player1], ["client 2", _player2]];

"DONE" call _fnc_runner;
