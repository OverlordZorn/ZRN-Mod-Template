/*
* Author: Zorn
* Marks a checklist item PASS, FAIL or SKIP, with an optional note (client).
* Logs it to this machine's RPT and sends it to the server, which logs it too (mptest_fnc_serverMark) -
* the server RPT then holds every mark. The mark also counts for the player task (mptest_fnc_taskReport). tools\mptest-report.ps1 drops the copies by machine, test and number.
*   ... | <machine> | <test> | MARK | <PASS/FAIL/SKIP> | #<number> | <note>
*
* Arguments:
* 0: Test id <STRING>
* 1: "PASS", "FAIL" or "SKIP" <STRING>
* 2: Note <STRING> (default: "")
* 3: Stringtable key of the answer, shown in the task <STRING> (default: the one of the result)
*
* Return Value:
* None
*
* Example:
* ["R03", "FAIL", "B hears only noise"] call mptest_fnc_mark;
*
* Public: No
*/

params [ ["_test", "", [""]], ["_result", "", [""]], ["_note", "", [""]], ["_key", "", [""]] ];

if !( _result in ["PASS", "FAIL", "SKIP"] ) exitWith {};

// the separator of the log fields can't be part of the note
_note = ( (_note splitString "|") joinString "/" ) trim [" ", 0];

mptest_markNumber = (missionNamespace getVariable ["mptest_markNumber", 0]) + 1;
if ( isNil "mptest_marks" ) then { mptest_marks = createHashMap };
mptest_marks set [_test, [_result, _note]];

private _details = format ["%1 | #%2 | %3", _result, mptest_markNumber, _note];
[_test, "MARK", _details] call mptest_fnc_log;
if !( isServer ) then {
    [call mptest_fnc_machineId, _test, _details] remoteExecCall ["mptest_fnc_serverMark", 2];
};

// the player task: the latest answer of this player counts
if ( _key isEqualTo "" ) then {
    _key = createHashMapFromArray [["PASS", "STR_mptest_ui_works"], ["FAIL", "STR_mptest_ui_broken"], ["SKIP", "STR_mptest_ui_skip"]] get _result;
};
["answer", _test, [call mptest_fnc_machineId, name player, _result, _key]] remoteExecCall ["mptest_fnc_taskReport", 2];

systemChat format ["MP-Test: %1 = %2%3", localize ((_test call mptest_fnc_test) getOrDefault ["title", _test]), localize _key, ["", " (" + _note + ")"] select (_note isNotEqualTo "")];
