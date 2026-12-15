/*
* Author: Zorn
* preInit on every machine. The server makes the id of this round: the same for every machine, so the report can tell
* rounds in one RPT apart.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* call mptest_fnc_preInit;
*
* Public: No
*/

if ( isServer ) then {
    private _utc = systemTimeUTC apply { [str _x, "0" + str _x] select (_x < 10) };
    private _session = format ["S%1%2%3T%4%5%6", _utc select 0, _utc select 1, _utc select 2, _utc select 3, _utc select 4, _utc select 5];
    missionNamespace setVariable ["mptest_session", _session, true];
};
