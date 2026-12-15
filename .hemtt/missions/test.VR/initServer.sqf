// the state of the tasks. Their scenes are built on demand (functions\fn_setup.sqf)
// free area for the scenes, away from the units of mission.sqm
mptest_scenePos = [200, 200, 0];
mptest_sceneObjects = [];

[] spawn mptest_fnc_taskServer;
