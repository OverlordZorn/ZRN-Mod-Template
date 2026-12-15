/*
* Author: Zorn
* Builds the scene of a task around mptest_scenePos, where the player stands and looks north.
* Put everything you create into mptest_sceneObjects, so it is gone before the next scene.
*
* Arguments:
* 0: Test id <STRING>
*
* Return Value:
* Scene complete <BOOL>
*
* Example:
* ["X01"] call mptest_fnc_scene;
*
* Public: No
*/

params ["_id"];

switch ( _id ) do {
    // CHANGE: the scenes of your tasks. May wait (uiSleep, waitUntil), it runs scheduled
    case "X01";
    case "X02": {
        mptest_flag = createVehicle ["Flag_White_F", mptest_scenePos getPos [12, 0], [], 0, "CAN_COLLIDE"];
        mptest_sceneObjects pushBack mptest_flag;
        !isNull mptest_flag
    };
    default { true };
};
