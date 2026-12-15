/*
* Author: Zorn
* Opens the checklist: list of the tests with their current mark, steps and expected result of the selected one,
* a note field and the buttons PASS / FAIL / SKIP. Each button marks the selected test (mptest_fnc_mark).
* Built from the game's own control classes on an empty display, so the mission needs no dialog config.
*
* Arguments:
* 0: Test to select <STRING> (default: "")
*
* Return Value:
* None
*
* Example:
* ["R03"] call mptest_fnc_openChecklist;
*
* Public: No
*/

params [ ["_selectId", "", [""]] ];

if ( !hasInterface || { isNull findDisplay 46 } ) exitWith {};

private _display = (findDisplay 46) createDisplay "RscDisplayEmpty";
if ( isNull _display ) exitWith {};

private _tests = "" call mptest_fnc_test;
private _x0 = safeZoneX + safeZoneW * 0.15;
private _y0 = safeZoneY + safeZoneH * 0.12;
private _w  = safeZoneW * 0.7;
private _h  = safeZoneH * 0.76;
private _line = 0.04;

private _fnc_ctrl = {
    params ["_class", "_pos"];
    private _ctrl = _display ctrlCreate [_class, -1];
    _ctrl ctrlSetPosition _pos;
    _ctrl ctrlCommit 0;
    _ctrl
};

private _background = ["RscText", [_x0, _y0, _w, _h]] call _fnc_ctrl;
_background ctrlSetBackgroundColor [0, 0, 0, 0.85];

private _title = ["RscText", [_x0, _y0, _w, _line]] call _fnc_ctrl;
_title ctrlSetBackgroundColor [0.77, 0.51, 0.08, 1];
_title ctrlSetText format ["%1   (%2)", localize "STR_mptest_ui_checklist", call mptest_fnc_machineId];

private _list = ["RscListBox", [_x0 + 0.01, _y0 + _line + 0.01, _w * 0.38, _h - _line * 4]] call _fnc_ctrl;
private _details = ["RscStructuredText", [_x0 + _w * 0.40, _y0 + _line + 0.01, _w * 0.59, _h - _line * 4]] call _fnc_ctrl;

private _noteLabel = ["RscText", [_x0 + 0.01, _y0 + _h - _line * 2.6, _w * 0.1, _line]] call _fnc_ctrl;
_noteLabel ctrlSetText localize "STR_mptest_ui_noteLabel";
private _note = ["RscEdit", [_x0 + 0.01 + _w * 0.1, _y0 + _h - _line * 2.6, _w * 0.88, _line]] call _fnc_ctrl;

uiNamespace setVariable ["mptest_checklist", [_display, _list, _details, _note]];

// the list text with the current mark of each test
private _fnc_fill = {
    params ["_list", "_tests"];
    private _selected = (lbCurSel _list) max 0;
    lbClear _list;
    private _marks = missionNamespace getVariable ["mptest_marks", createHashMap];
    {
        private _id = _x get "id";
        private _label = localize (_x get "title");
        private _mark = (_marks getOrDefault [_id, ["----", ""]]) select 0;
        private _index = _list lbAdd format ["[%1]  %2", _mark, _label];
        _list lbSetData [_index, _id];
        _list lbSetColor [_index, switch (_mark) do {
            case "PASS": { [0.4, 1, 0.4, 1] };
            case "FAIL": { [1, 0.4, 0.4, 1] };
            case "SKIP": { [0.7, 0.7, 0.7, 1] };
            default      { [1, 1, 1, 1] };
        }];
    } forEach _tests;
    _list lbSetCurSel _selected;
};
mptest_fnc_checklistFill = _fnc_fill;

_list ctrlAddEventHandler ["LBSelChanged", {
    params ["_list", "_index"];
    private _test = ("" call mptest_fnc_test) select _index;
    private _id = _test get "id";
    private _text = format ["<t size='1.2' font='PuristaBold'>%1</t><br/><br/>", localize (_test get "title")];
    { _text = _text + format ["%1. %2<br/>", _forEachIndex + 1, localize (_x select 0)] } forEach (_test get "steps");
    _text = _text + format ["<br/><t font='PuristaBold'>%1</t><br/>%2", localize "STR_mptest_ui_expected", localize (_test get "expected")];
    private _mark = (missionNamespace getVariable ["mptest_marks", createHashMap]) getOrDefault [_id, []];
    if ( _mark isNotEqualTo [] ) then {
        _text = _text + format ["<br/><br/><t font='PuristaBold'>%3</t> %1 %2", _mark select 0, _mark select 1, localize "STR_mptest_ui_yourMark"];
    };
    ((uiNamespace getVariable ["mptest_checklist", []]) param [2, controlNull]) ctrlSetStructuredText parseText _text;
}];

[_list, _tests] call _fnc_fill;
if ( _selectId isNotEqualTo "" ) then { _list lbSetCurSel ((_tests findIf { (_x get "id") isEqualTo _selectId }) max 0) };

// PASS / FAIL / SKIP / close
private _buttonW = (_w - 0.05) / 4;
{
    _x params ["_text", "_result", "_color"];
    private _button = ["RscButton", [_x0 + 0.01 + _forEachIndex * (_buttonW + 0.01), _y0 + _h - _line * 1.3, _buttonW, _line]] call _fnc_ctrl;
    _button ctrlSetText _text;
    _button ctrlSetBackgroundColor _color;
    _button setVariable ["mptest_result", _result];
    _button ctrlAddEventHandler ["ButtonClick", {
        params ["_button"];
        (uiNamespace getVariable ["mptest_checklist", []]) params ["_display", "_list", "", "_note"];
        private _result = _button getVariable ["mptest_result", ""];
        if ( _result isEqualTo "" ) exitWith { _display closeDisplay 2 };
        private _index = lbCurSel _list;
        if ( _index < 0 ) exitWith {};
        [_list lbData _index, _result, ctrlText _note] call mptest_fnc_mark;
        _note ctrlSetText "";
        [_list, "" call mptest_fnc_test] call mptest_fnc_checklistFill;
    }];
} forEach [
    [localize "STR_mptest_ui_works",  "PASS", [0.1, 0.45, 0.1, 1]],
    [localize "STR_mptest_ui_broken", "FAIL", [0.55, 0.1, 0.1, 1]],
    [localize "STR_mptest_ui_skip",   "SKIP", [0.35, 0.35, 0.35, 1]],
    [localize "STR_mptest_ui_close",  "",     [0.2, 0.2, 0.2, 1]]
];
