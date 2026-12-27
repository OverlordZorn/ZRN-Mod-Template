/*
* Author: Zorn
* The sign "this is for you": white on red at the top of the screen, also over the map. It says that the test waits for
* the person at the PC, and for what. No sign means: nothing to do, the test runs by itself.
* It flashes when it appears. With a time as the 2nd argument it shrinks to one line after that, for tasks that take longer.
* The same text again changes nothing, so it can be called every second.
*
* Arguments:
* 0: What to do <STRING> (default: "" = take the sign away)
* 1: Shrink after this many seconds <NUMBER> (default: 0 = stays big)
*
* Return Value:
* None
*
* Example:
* ["Press F to light the cigarette"] call autotest_fnc_yourTurn;
* [] call autotest_fnc_yourTurn;
*
* Public: No
*/

params [ ["_text", "", [""]], ["_shrinkAfter", 0, [0]] ];

if ( !hasInterface || { _text isEqualTo (missionNamespace getVariable ["autotest_yourTurnText", ""]) } ) exitWith {};
autotest_yourTurnText = _text;
if ( _text isEqualTo "" ) exitWith { "autotest_yourTurn" cutFadeOut 0; };

[_text, _shrinkAfter] spawn {
    disableSerialization;
    params ["_text", "_shrinkAfter"];
    // changed or taken away before this script got its turn
    if ( autotest_yourTurnText isNotEqualTo _text ) exitWith {};

    "autotest_yourTurn" cutRsc ["RscTitleDisplayEmpty", "PLAIN", 0, true];
    private _display = uiNamespace getVariable ["RscTitleDisplayEmpty", displayNull];
    if ( isNull _display ) exitWith {};
    private _box = _display ctrlCreate ["RscStructuredText", -1];

    // text, not parseText: the text may hold any character
    private _part = {
        params ["_line", "_size", "_font"];
        ( text _line ) setAttributes ["align", "center", "size", str _size, "font", _font, "color", "#ffffff", "shadow", "0"]
    };
    private _place = {
        params ["_content", "_width"];
        _box ctrlSetStructuredText _content;
        _box ctrlSetPosition [safeZoneX + (safeZoneW - _width) / 2, safeZoneY + 0.01 * safeZoneH, _width, 0.1];
        _box ctrlCommit 0;
        _box ctrlSetPositionH ( ctrlTextHeight _box + 0.008 * safeZoneH );
        _box ctrlCommit 0;
    };

    private _title = ["YOUR TURN", "DU BIST DRAN"] select ( language isEqualTo "German" );
    [composeText [[_title, 2.4, "PuristaBold"] call _part, lineBreak, [_text, 1.2, "PuristaMedium"] call _part], 0.4 * safeZoneW] call _place;

    // flash: dark, bright. uiSleep, because the test may hold the time
    for "_i" from 1 to 6 do {
        _box ctrlSetBackgroundColor ( [[0.85, 0, 0, 1], [0.25, 0, 0, 1]] select ( _i % 2 isEqualTo 1 ) );
        uiSleep 0.25;
    };

    if ( _shrinkAfter <= 0 ) exitWith {};
    uiSleep _shrinkAfter;
    if ( isNull _box ) exitWith {};
    // composeText for a single part too: without it the attributes have no effect
    [composeText [[format ["%1: %2", _title, _text], 1, "PuristaBold"] call _part], 0.3 * safeZoneW] call _place;
};
