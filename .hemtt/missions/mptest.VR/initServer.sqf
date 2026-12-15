// MP test, server: respawn point, the test object, state of the player tasks, checks, unattended scenario.
private _base = [1704, 5180, 0];
private _marker = createMarker ["respawn_west", _base];
_marker setMarkerType "respawn_inf";

// CHANGE: what your tests need. This flag is the example's object
mptest_flag = createVehicle ["Flag_White_F", _base vectorAdd [0, 40, 0], [], 0, "CAN_COLLIDE"];
publicVariable "mptest_flag";
[1] call mptest_fnc_setFlag;

[] spawn mptest_fnc_taskServer;
[] spawn mptest_fnc_runChecks;

// unattended round with two clients (tools\mptest-local.ps1)
if ( fileExists "scenario.txt" ) then { [] spawn mptest_fnc_scenario };
