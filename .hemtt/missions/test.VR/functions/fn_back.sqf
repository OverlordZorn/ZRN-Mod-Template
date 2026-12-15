/*
* Author: Zorn
* Link "Back to the start": removes the current scene and takes the player back to where the mission started.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* call mptest_fnc_back;
*
* Public: No
*/

if ( missionNamespace getVariable ["mptest_settingUp", false] ) exitWith {};

call mptest_fnc_clean;
mptest_startPos params ["_pos", "_dir"];
player setPosATL _pos;
player setDir _dir;
openMap false;
