/*
* Author: Zorn
* Logs a client's checklist mark in the server RPT, under the client's machine id (mptest_fnc_mark).
*
* Arguments:
* 0: Machine id of the client <STRING>
* 1: Test id <STRING>
* 2: Details of the mark: "<result> | #<number> | <note>" <STRING>
*
* Return Value:
* None
*
* Example:
* ["client:Zorn#Xk3fQa", "R03", "PASS | #1 | "] remoteExecCall ["mptest_fnc_serverMark", 2];
*
* Public: No
*/

params [ ["_machine", "", [""]], ["_test", "", [""]], ["_details", "", [""]] ];

if ( !isServer || { _machine isEqualTo "" } ) exitWith {};

[_test, "MARK", _details, _machine] call mptest_fnc_log;
