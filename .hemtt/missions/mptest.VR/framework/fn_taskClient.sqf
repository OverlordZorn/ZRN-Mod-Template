/*
* Author: Zorn
* The player tasks on this client: one parent task per group and one task per test, created locally in the player's
* language from the server's state (mptest_taskState), so late joiners see the current state too. Once a second:
* - checks this client's step conditions and reports them to the server,
* - takes over a changed state: task state, check boxes, answers; a notification only for a test that was decided,
* - when the current task is decided, the next open one becomes the current task. Players may pick any other,
* - the sign "your turn" stands as long as a task waits for this player. Not for tasks of the type "wait", which the game
*   decides alone, and not in the unattended round (tools\mptest-local.ps1).
* After a respawn the tasks are created again for the new unit. Uses only commands of the game, no CBA.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* [] spawn mptest_fnc_taskClient;
*
* Public: No
*/

if ( !hasInterface || { !canSuspend } || { !isNil "mptest_tasks" } ) exitWith {};
mptest_tasks = createHashMap;

waitUntil { uiSleep 0.5; !isNull player && { !isNil "mptest_taskState" } };

private _tests = (call mptest_fnc_test) select { (_x get "id") in mptest_taskState };
private _groups = [];
{ _groups pushBackUnique (_x get "group") } forEach _tests;

private _unit = objNull;
private _parents = createHashMap;
private _records = createHashMap;
private _states = createHashMap;
private _seen = createHashMap;
private _targets = createHashMap;
private _reported = createHashMap;
private _unattended = fileExists "scenario.txt";

while { true } do {
    // ------------------------------------------------------------ create: at the start and for a new unit
    if ( alive player && { player isNotEqualTo _unit } ) then {
        _unit = player;
        { player removeSimpleTask _x } forEach (values mptest_tasks + values _parents);
        _targets = createHashMap;
        _seen = createHashMap;
        // the new tasks are all open: forget the old states, so the decided ones are set again
        _states = createHashMap;
        if !( player diarySubjectExists "mptest_tasks" ) then {
            player createDiarySubject ["mptest_tasks", localize "STR_mptest_ui_subject"];
            _records = createHashMap;
        };

        // the game lists tasks in the order they are created
        {
            private _group = _x;
            private _parent = player createSimpleTask [_group];
            _parents set [_group, _parent];
            private _children = _tests select { (_x get "group") isEqualTo _group };
            {
                private _task = player createSimpleTask [_x get "id", _parent];
                _task setSimpleTaskType (_x getOrDefault ["type", "default"]);
                mptest_tasks set [_x get "id", _task];
            } forEach _children;
        } forEach _groups;
    };

    // ------------------------------------------------------------ take over the state
    {
        private _test = _x;
        private _id = _test get "id";
        private _task = mptest_tasks get _id;
        private _entry = mptest_taskState get _id;
        private _title = localize (_test get "title");

        if ( str _entry isNotEqualTo (_seen getOrDefault [_id, ""]) ) then {
            _seen set [_id, str _entry];
            private _text = [_test] call mptest_fnc_taskText;
            _task setSimpleTaskDescription [_text, _title, _title];
            if ( _id in _records ) then {
                player setDiaryRecordText [["mptest_tasks", _records get _id], [_title, _text]];
            };

            private _state = _entry select 2;
            private _old = _states getOrDefault [_id, ""];
            _states set [_id, _state];
            // "CREATED" takes the current task away from the player. The current one is open anyway ("Assigned"): leave it
            private _isCurrent = currentTask player isEqualTo _task;
            if ( _state isNotEqualTo _old && { !(_isCurrent && { _state isEqualTo "CREATED" }) } ) then { _task setTaskState _state };
            if ( _old isNotEqualTo "" && { _state isNotEqualTo _old } && { _state isNotEqualTo "CREATED" } ) then {
                private _class = createHashMapFromArray [["SUCCEEDED", "TaskSucceeded"], ["FAILED", "TaskFailed"], ["CANCELED", "TaskCanceled"]] get _state;
                [_class, ["", _title]] call BIS_fnc_showNotification;
            };
        };

        // where to go: an object, a position or nothing (yet)
        if ( "target" in _test ) then {
            private _target = call (_test get "target");
            if ( !isNil "_target" && { _target isNotEqualTo (_targets getOrDefault [_id, []]) } ) then {
                _targets set [_id, _target];
                if ( _target isEqualType objNull ) then { _target = getPosATL _target };
                if ( _target isNotEqualTo [0, 0, 0] ) then { _task setSimpleTaskDestination _target };
            };
        };
    } forEach _tests;

    // progress per group in the title. The parent is never completed: that would complete its children too
    {
        private _group = _x;
        private _children = _tests select { (_x get "group") isEqualTo _group };
        private _decided = { (_states get (_x get "id")) isNotEqualTo "CREATED" } count _children;
        private _title = format ["%1 (%2/%3)", localize _group, _decided, count _children];
        if ( _title isNotEqualTo (_seen getOrDefault [_group, ""]) ) then {
            _seen set [_group, _title];
            (_parents get _group) setSimpleTaskDescription [localize "STR_mptest_ui_groupText", _title, _title];
        };
    } forEach _groups;

    // the same texts in the diary; the newest record is on top
    if ( count _records == 0 ) then {
        private _reversed = +_tests;
        reverse _reversed;
        {
            _records set [_x get "id", player createDiaryRecord ["mptest_tasks", [localize (_x get "title"), [_x] call mptest_fnc_taskText]]];
        } forEach _reversed;
    };

    // ------------------------------------------------------------ the next open task
    private _current = currentTask player;
    private _currentId = "";
    { if ( _y isEqualTo _current ) exitWith { _currentId = _x } } forEach mptest_tasks;
    if ( alive player && { _currentId isEqualTo "" || { (_states get _currentId) isNotEqualTo "CREATED" } } ) then {
        private _index = _tests findIf { (_states get (_x get "id")) isEqualTo "CREATED" };
        if ( _index != -1 ) then {
            private _next = _tests select _index;
            // the game ignores the task it had last, even when it isn't current any more: taskNull first
            player setCurrentTask taskNull;
            player setCurrentTask (mptest_tasks get (_next get "id"));
            ["TaskAssigned", ["", localize (_next get "title")]] call BIS_fnc_showNotification;
        };
    };

    // ------------------------------------------------------------ is it this player's turn?
    if !( _unattended ) then {
        private _me = call mptest_fnc_machineId;
        private _mine = _tests select {
            private _id = _x get "id";
            (_states get _id) isEqualTo "CREATED"
            && { (_x getOrDefault ["type", ""]) isNotEqualTo "wait" }
            && { ((mptest_taskState get _id) select 1) findIf { (_x select 0) isEqualTo _me } == -1 }
        };
        private _sign = "";
        if ( _mine isNotEqualTo [] ) then {
            private _index = _mine findIf { (mptest_tasks get (_x get "id")) isEqualTo (currentTask player) };
            _sign = format [localize "STR_mptest_ui_yourTurn", localize ((_mine select (_index max 0)) get "title"), count _mine];
        };
        [_sign, 10] call mptest_fnc_yourTurn;
    };

    // ------------------------------------------------------------ steps this client can detect
    {
        private _key = str _x;
        if ( diag_tickTime - (_reported getOrDefault [_key, -10]) < 5 ) then { continue };
        _reported set [_key, diag_tickTime];
        ["step", _x select 0, _x select 1, call mptest_fnc_machineId] remoteExecCall ["mptest_fnc_taskReport", 2];
    } forEach ("client" call mptest_fnc_taskSteps);

    uiSleep 1;
};
