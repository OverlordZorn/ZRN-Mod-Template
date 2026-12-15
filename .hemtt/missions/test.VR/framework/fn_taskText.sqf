/*
* Author: Zorn
* The text of a task in this player's language: why, who, numbered steps (detected ones with a check box), the expected
* result, links, the answer buttons and who has answered what. For the task and for its record in the diary.
*
* Arguments:
* 0: Test <HASHMAP>
*
* Return Value:
* Text <STRING>
*
* Example:
* ["R03" call mptest_fnc_test] call mptest_fnc_taskText;
*
* Public: No
*/

params ["_test"];

private _id = _test get "id";
((missionNamespace getVariable ["mptest_taskState", createHashMap]) getOrDefault [_id, [[], [], "CREATED"]]) params ["_times", "_answers"];

private _fnc_head = { format ["<font face='PuristaBold' color='#e0a030'>%1</font><br/>", localize _this] };
private _lines = [];

if ( "why" in _test ) then { _lines append ["STR_mptest_ui_why" call _fnc_head, localize (_test get "why"), "<br/><br/>"] };
if ( "who" in _test ) then { _lines append ["STR_mptest_ui_who" call _fnc_head, localize (_test get "who"), "<br/><br/>"] };

_lines pushBack ("STR_mptest_ui_steps" call _fnc_head);
private _detects = false;
{
    private _box = "";
    if ( count _x > 1 ) then {
        _detects = true;
        _box = ["<font color='#a0a0a0'>[  ]</font> ", "<font color='#70d070'>[x]</font> "] select ((_times param [_forEachIndex, -1]) >= 0);
    };
    _lines pushBack format ["%1. %2%3<br/>", _forEachIndex + 1, _box, localize (_x select 0)];
} forEach (_test get "steps");
if ( _detects ) then { _lines pushBack format ["<font color='#a0a0a0'>%1</font><br/>", localize "STR_mptest_ui_detected"] };

_lines append ["<br/>", "STR_mptest_ui_expected" call _fnc_head, localize (_test get "expected"), "<br/>"];

private _links = _test getOrDefault ["links", []];
if ( _links isNotEqualTo [] ) then {
    _lines append ["<br/>", "STR_mptest_ui_go" call _fnc_head];
    { _lines pushBack format ["<execute expression='%2'>%1</execute><br/>", localize (_x select 0), _x select 1] } forEach _links;
};

// the question; a test the game decides alone still takes "doesn't work"
private _choices = _test getOrDefault ["answers", []];
_lines append ["<br/>", (["STR_mptest_ui_askAuto", _test getOrDefault ["question", "STR_mptest_ui_ask"]] select (_choices isNotEqualTo [])) call _fnc_head];
if ( _choices isEqualTo [] ) then { _choices = [["broken", "STR_mptest_ui_broken", "FAIL"]] };
{
    _x params ["_code", "_key", "_result"];
    _lines pushBack format ["<execute expression='[""%1"", ""%2""] call mptest_fnc_taskAnswer'><font color='%3'>[ %4 ]</font></execute>   ",
        _id, _code, createHashMapFromArray [["PASS", "#70d070"], ["FAIL", "#e07070"], ["SKIP", "#b0b0b0"]] get _result, localize _key];
} forEach (_choices + [["skip", "STR_mptest_ui_skip", "SKIP"]]);
_lines pushBack format ["<br/><execute expression='[""%1""] call mptest_fnc_openChecklist'>[ %2 ]</execute><br/>", _id, localize "STR_mptest_ui_note"];

_lines append ["<br/>", "STR_mptest_ui_answers" call _fnc_head];
if ( _answers isEqualTo [] ) then {
    _lines pushBack localize "STR_mptest_ui_nobody";
} else {
    { _lines pushBack format ["%1: %2<br/>", _x select 1, localize (_x select 3)] } forEach _answers;
};

_lines joinString ""
