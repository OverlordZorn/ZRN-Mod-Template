// SUBJECT shots: pictures of SUBJECT, in Screenshots\FOLDERNAME\<name>.png:
//   <name>   what it shows (one line per picture or group of pictures)
// The RPT gets "[TAG][subjectshots] ..." lines: one "shot|<name>|true" per picture, "done|true" at the end.
// Screenshots need HDR quality >= 16 and no -profiles parameter. The screenshot command leaves out the UI.
//
// Run it chained last, after a modset:  hemtt launch default subjectshots

if !( hasInterface ) exitWith {};

// the backslash written as a character code, so no tool reads it as an escape
#define FOLDER ("FOLDERNAME" + toString [92])

subjectshots_fnc_log = { diag_log text ("[TAG][subjectshots] " + (_this joinString "|")); };

// a moment after the camera jumps (camCommit 0) for the motion blur to settle, and a few frames after the shot, as the
// file is written a few frames later - moving on too early puts the next view into it
subjectshots_fnc_shot = {
    params ["_name"];
    uiSleep 0.6;
    private _ok = screenshot (FOLDER + _name + ".png");
    if !( _ok ) then { ["ERROR", "screenshot failed", _name] call subjectshots_fnc_log; };
    private _frame = diag_frameNo;
    waitUntil { diag_frameNo > _frame + 2 };
    ["shot", _name, str _ok] call subjectshots_fnc_log;
    _ok
};

// the camera from a point to a point, both in world (AGL) positions
subjectshots_fnc_aim = {
    params ["_cam", "_from", "_to", ["_fov", 0.75]];
    _cam camSetPos _from;
    _cam camSetTarget _to;
    _cam camSetFov _fov;
    _cam camCommit 0;
};

[] spawn {
    if ( isClass (configFile >> "CfgPatches" >> "cba_settings") ) then {
        waitUntil { missionNamespace getVariable ["cba_settings_ready", false] };
    };
    waitUntil { !isNull player && { time > 1 } };
    uiSleep 1;

    // fixed light and weather, so pictures of different runs compare
    setDate [2035, 6, 21, 12, 0];
    0 setFog 0;
    0 setOvercast 0;
    forceWeatherChange;
    showCinemaBorder false;
    cameraEffectEnableHUD false;

    // --- scene: away from the player, on the VR ground
    private _origin = (getPosATL player) vectorAdd [0, 40, 0];
    _origin set [2, 0];
    private _spawned = [];
    private _obj = createVehicle ["Land_VR_Block_02_F", [0, 0, 0], [], 0, "CAN_COLLIDE"];
    _obj setPosATL _origin;
    _spawned pushBack _obj;

    private _cam = "camera" camCreate (_origin vectorAdd [0, -5, 2]);
    _cam cameraEffect ["internal", "back"];
    uiSleep 1;  // let the textures stream in

    // [file, camera (model: [x, forward, up]), target (model)]; model +x = the viewer's left from the front
    {
        _x params ["_file", "_camPos", "_targetPos", ["_fov", 0.75]];
        [_cam, _obj modelToWorld _camPos, _obj modelToWorld _targetPos, _fov] call subjectshots_fnc_aim;
        [_file] call subjectshots_fnc_shot;
    } forEach [
        ["front", [0, 4, 1.5], [0, 0, 0.5]],
        ["left",  [3, 3, 1.8], [0, 0, 0.5]]
    ];

    _cam cameraEffect ["terminate", "back"];
    camDestroy _cam;
    { deleteVehicle _x } forEach _spawned;

    ["done", "true"] call subjectshots_fnc_log;
    // flag for init3DEN.sqf: the editor quits the game once the preview has ended
    uiNamespace setVariable ["subjectshots_done", true];
    endMission "END1";
    uiSleep 10;
    forceEnd;
};
