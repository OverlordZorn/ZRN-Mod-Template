/*
* Author: Zorn
* Puts the player at the place of a task, for the links in the task texts.
*
* Arguments:
* 0: Name of the place <STRING>
*
* Return Value:
* None
*
* Example:
* ["flag"] call mptest_fnc_teleport;
*
* Public: No
*/

params [ ["_place", "", [""]] ];

// CHANGE: the places of your tasks: what to look at, and from how far
private _target = switch ( _place ) do {
    case "flag": { missionNamespace getVariable ["mptest_flag", objNull] };
    default { objNull };
};
if ( isNull _target ) exitWith {};

player setPosATL (_target getPos [12, 180]);
player setDir (player getDir _target);
