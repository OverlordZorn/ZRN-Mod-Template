/*
* Author: Zorn
* One step of the scenario on a client (scheduled), called by mptest_fnc_scenario on the server.
* Sends the result back as the missionNamespace variable named in argument 0. Always an array that isn't empty:
* the server reads [] as "no answer".
*
* Arguments:
* 0: Name of the answer variable <STRING>
* 1: Action: "ready", "flag", "teleport", "tasks", "answerTask" <STRING>
* 2: Arguments of the action <ARRAY>
*
* Return Value:
* None
*
* Example:
* ["mptest_answer_1", "flag", []] remoteExec ["mptest_fnc_scenarioClient", _unit];
*
* Public: No
*/

params [ ["_key", "", [""]], ["_action", "", [""]], ["_arguments", [], [[]]] ];

if ( !hasInterface || { !canSuspend } ) exitWith {};

private _result = switch ( _action ) do {

    // [start checks done, joined in progress, fps]
    case "ready": {
        private _end = diag_tickTime + 60;
        waitUntil { uiSleep 0.25; (missionNamespace getVariable ["mptest_checksDone", false]) || { diag_tickTime > _end } };
        [missionNamespace getVariable ["mptest_checksDone", false], didJIP, round diag_fps]
    };

    // CHANGE: what this client sees of your feature. Raw values, not only true or false
    case "flag": { [flagAnimationPhase mptest_flag] };

    case "teleport": {
        _arguments params ["_position"];
        player setPosATL _position;
        uiSleep 2;
        [getPosATL player]
    };

    // the player tasks as the game shows them here: [[[test id, state], ...]]
    case "tasks": {
        [ (keys mptest_tasks) apply { [_x, toUpper taskState (mptest_tasks get _x)] } ]
    };

    // like a click on an answer in the text of a task
    case "answerTask": {
        _arguments call mptest_fnc_taskAnswer;
        [true]
    };

    default { [false, "unknown action " + _action] };
};

missionNamespace setVariable [_key, _result, 2];
