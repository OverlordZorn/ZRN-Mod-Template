/*
* Author: Zorn
* Sets the scene of a task up, also again: what is left of the last time is deleted first.
* Place things by script and away from the units of mission.sqm, so every try starts the same.
*
* Arguments:
* 0: Name of the scene <STRING>
*
* Return Value:
* None
*
* Example:
* ["flag"] call mptest_fnc_setup;
*
* Public: No
*/

params [ ["_scene", "", [""]] ];

switch ( _scene ) do {
    // CHANGE: the scenes of your tasks
    case "flag": {
        deleteVehicle (missionNamespace getVariable ["mptest_flag", objNull]);
        mptest_flag = createVehicle ["Flag_White_F", [0, -60, 0], [], 0, "CAN_COLLIDE"];
    };
};
