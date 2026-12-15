/*
* Author: Zorn
* Removes the current scene: everything a scene has put into mptest_sceneObjects.
*
* Arguments:
* None
*
* Return Value:
* None
*
* Example:
* call mptest_fnc_clean;
*
* Public: No
*/

{ deleteVehicle _x } forEach mptest_sceneObjects;
mptest_sceneObjects = [];

// CHANGE: what your scenes leave behind besides objects (settings, hints, action menu entries)
