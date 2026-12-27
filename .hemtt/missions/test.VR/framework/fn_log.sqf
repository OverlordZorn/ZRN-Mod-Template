/*
* Author: Zorn
* Writes one line of the MP test to the RPT. Every line has the same fixed fields, so the RPTs of the server and
* of several clients can be merged by tools\mptest-report.ps1:
*   [<mptest_logTag of description.ext>] <UTC time> | <session> | <machine> | <test id> | <status> | <details>
* Status: PASS, FAIL (automatic checks), INFO (measured facts), MARK (a player's PASS/FAIL/SKIP in the checklist).
* Details of a check start with the check's name: "<check> | <value>". FAIL lines also go to the chat.
* Give every check its own name: in a round with players, a later PASS with the same name replaces an earlier FAIL.
*
* Arguments:
* 0: Test id, e.g. "R03" <STRING>
* 1: Status: "PASS", "FAIL", "INFO" or "MARK" <STRING>
* 2: Details <ANY> (default: "")
* 3: Machine id, only to log on behalf of another machine (marks relayed to the server) <STRING> (default: this machine)
*
* Return Value:
* None
*
* Example:
* ["X01", "PASS", "flag | 1 flag"] call mptest_fnc_log;
*
* Public: No
*/

params [ ["_test", "", [""]], ["_status", "INFO", [""]], ["_details", ""], ["_machine", "", [""]] ];

if !( _details isEqualType "" ) then { _details = str _details };

// one line per entry: no line breaks inside the details
_details = ( _details splitString (toString [10, 13]) ) joinString " ";

if ( _machine isEqualTo "" ) then { _machine = call mptest_fnc_machineId };

private _pad = {
    params ["_number", "_width"];
    private _text = str _number;
    while { count _text < _width } do { _text = "0" + _text };
    _text
};

systemTimeUTC params ["_year", "_month", "_day", "_hour", "_minute", "_second", "_ms"];
private _time = format ["%1-%2-%3T%4:%5:%6.%7Z",
    _year,
    [_month, 2] call _pad,
    [_day, 2] call _pad,
    [_hour, 2] call _pad,
    [_minute, 2] call _pad,
    [_second, 2] call _pad,
    [_ms, 3] call _pad
];

private _line = format ["[%7] %1 | %2 | %3 | %4 | %5 | %6",
    _time,
    missionNamespace getVariable ["mptest_session", "-"],
    _machine,
    _test,
    _status,
    _details,
    getText (missionConfigFile >> "mptest_logTag")
];
diag_log text _line;

if ( _status isEqualTo "FAIL" && { hasInterface } ) then {
    systemChat format ["MP-Test FAIL %1: %2", _test, _details];
};
