/*
* Author: Zorn
* A player's click on an answer in the text of a task (client).
*
* Arguments:
* 0: Test id <STRING>
* 1: Code of the answer: one of the test's "answers", "broken" or "skip" <STRING>
*
* Return Value:
* None
*
* Example:
* ["R03", "noisy"] call mptest_fnc_taskAnswer;
*
* Public: No
*/

params [ ["_id", "", [""]], ["_code", "", [""]] ];

private _answers = ((_id call mptest_fnc_test) getOrDefault ["answers", []]) + [
    ["broken", "STR_mptest_ui_broken", "FAIL"],
    ["skip",   "STR_mptest_ui_skip",   "SKIP"]
];
private _index = _answers findIf { (_x select 0) isEqualTo _code };
if ( _index == -1 ) exitWith {};

(_answers select _index) params ["", "_key", "_result"];

// the code is the same in every language: that goes into the log
[_id, _result, ["answer: " + _code, ""] select (_code in ["works", "broken", "skip"]), _key] call mptest_fnc_mark;
