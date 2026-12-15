/*
* Author: Zorn
* Puts the player at a point (client), for the links in the task texts.
*
* Arguments:
* 0: Name of the point <STRING>
*
* Return Value:
* None
*
* Example:
* ["flag"] call mptest_fnc_teleport;
*
* Public: No
*/

params [ ["_point", "", [""]] ];

if ( _point isEqualTo "flag" && { !isNil "mptest_flag" } ) then {
    player setPosATL (mptest_flag getPos [12, 180]);
};
