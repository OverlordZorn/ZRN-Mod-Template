# Camera recipes

All from working Immersive Cigs missions. One camera, created once, moved with `camSetPos`/`camSetTarget`/`camCommit 0` per shot, is faster than create/destroy per shot (no extra streaming wait). Always end with `cameraEffect ["terminate", "back"]; camDestroy`.

## Basic camera

```sqf
private _cam = "camera" camCreate _posAGL;
_cam cameraEffect ["internal", "back"];
showCinemaBorder false;
cameraEffectEnableHUD false;
uiSleep 1;  // textures stream in

// per shot
_cam camSetPos _fromAGL;
_cam camSetTarget _toAGL;      // a position or an object
_cam camSetFov 0.35;           // 0.75 = normal view, 0.2 = tele close-up
_cam camCommit 0;
["name"] call subjectshots_fnc_shot;
```

`camCreate`/`camSetPos`/`camSetTarget` take AGL; `eyePos` and `modelToWorldWorld` give ASL -> `ASLToAGL`.

## Face close-up (worn items: cigarette, goggles, headgear)

From `brandshots.VR`. Aim where the **head** looks, not the body: the idle animation turns the head now and then.

```sqf
subjectshots_fnc_faceCam = {
    params ["_unit", "_angle", "_dist", "_fov"];   // angle 0 = front, 90 = side
    private _eye = eyeDirection _unit;
    private _dir = (_eye select 0) atan2 (_eye select 1) + _angle;
    private _aim = (eyePos _unit) vectorAdd [0, 0, -0.06];          // the mouth
    private _camPos = _aim vectorAdd [_dist * sin _dir, _dist * cos _dir, 0.02];
    private _cam = "camera" camCreate ASLToAGL _camPos;
    _cam cameraEffect ["internal", "back"];
    _cam camSetTarget ASLToAGL _aim;
    _cam camSetFov _fov;
    _cam camCommit 0;
    _cam
};
// front 0.9 m fov 0.18; side 0.8 m fov 0.2; three-quarter 20 deg
```

Tall helmets: aim 5 cm above the mouth (`headgear.VR`). Freeze the unit (`enableSimulation false`) before placing the camera.

## Small objects on the ground (a row + close-ups)

From `lightershots.VR`: objects 12 cm apart on a line 20 m in front of the player, weapon holders in a second row behind; a table of camera offsets relative to the row:

```sqf
private _dir = getDir player;
private _base = player getPos [20, _dir]; _base set [2, 0];
private _target = (_base getPos [0.07, _dir]) vectorAdd [0, 0, 0.01];
{
    _x params ["_file", "_back", "_side", "_up"];
    private _pos = (_target getPos [_back, _dir + 180]) getPos [_side, _dir + 90];
    _pos set [2, _up];
    _cam camSetPos _pos; _cam camSetTarget _target; _cam camSetFov 0.35; _cam camCommit 0;
    [_file] call subjectshots_fnc_shot;
} forEach [
    ["row_front", 0.55, 0, 0.30],
    ["row_left", 0.45, -0.35, 0.25],
    ["row_top", 0.05, 0, 0.62],
    ["row_low", 0.45, 0.15, 0.06]
];
```

Place with `createVehicle [class, [0,0,0], [], 0, "CAN_COLLIDE"]` then `setPosATL` (createVehicle at the spot can shift it). Items in cargo: `GroundWeaponHolder_Scripted` / `WeaponHolderSimulated_Scripted` + `addItemCargoGlobal` / `addMagazineCargoGlobal`.

Close-up of one object: `_obj getPos [0.16, getDir _obj + 200]`, height 0.11, target `getPosATL _obj vectorAdd [0,0,0.005]`, fov 0.35.

## A model from many angles (model-relative)

From `vendingshots.VR`. Offsets in the model's own frame, so the table stays right whatever the object's direction:

```sqf
subjectshots_fnc_aim = {
    params ["_cam", "_from", "_to", ["_fov", 0.75]];
    _cam camSetPos _from; _cam camSetTarget _to; _cam camSetFov _fov; _cam camCommit 0;
};
// [object, file, camera [x, forward, up], target [x, forward, up]]; model +x = the viewer's left from the front
{
    _x params ["_obj", "_file", "_camPos", "_targetPos"];
    [_cam, _obj modelToWorld _camPos, _obj modelToWorld _targetPos] call subjectshots_fnc_aim;
    [_file] call subjectshots_fnc_shot;
} forEach [
    [_machine, "front", [0, 2.3, 1.6],    [0, 0.15, 1.55]],
    [_machine, "left",  [1.5, 1.8, 1.75], [0, 0.15, 1.55]],
    [_machine, "back",  [0, -1.5, 1.55],  [0, 0.12, 1.55]]
];
```

Write a comment per row saying what it is meant to show - it makes a picture that misses its target obvious.

## Memory points

- Camera as the mod uses it: from `selectionPosition ["view", "Memory"]` to `["view_target", "Memory"]` via `modelToWorld`.
- Make an invisible point visible (where an ACE node or a UI anchor sits):
  ```sqf
  private _m = createSimpleObject ["Sign_Sphere10cm_F", _obj modelToWorldWorld (_obj selectionPosition [_point, "Memory"]), true];
  _m setObjectTexture [0, "#(argb,8,8,3)color(1,0,1,1)"];   // magenta
  _m setObjectScale 0.3;
  ```
- Put an object at a memory point: `setPosASL (_obj modelToWorldWorld (_obj selectionPosition [...]))`.

## Context

- Against a wall: spawn a vanilla wall (`Land_Mil_WallBig_4m_F`, fallback `Land_VR_Block_02_F`) and fit it from `boundingBoxReal` behind the object - see `vendingshots_fnc_wall`.
- Every variant x every state: two nested loops, change the look, `uiSleep 1`, then the camera table; file `<view>_<state>`.
- The mod's own camera dialog: open it, `waitUntil { !isNull findDisplay <idd> || timeout }`, `uiSleep 1`, shoot (3D only), `closeDisplay 2`, wait until closed.
