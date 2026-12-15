/*
* Author: Zorn
* The id of this machine in the log lines:
*   "server"               dedicated server
*   "hc"                   headless client
*   "host:<name>#<hash>"   listen server host or singleplayer
*   "client:<name>#<hash>" a client
* <hash>: the first 6 characters of the hash of the Steam UID - tells two players with the same name apart,
* without writing the UID into the RPT. Cached once the UID is known.
*
* Arguments:
* None
*
* Return Value:
* Machine id <STRING>
*
* Example:
* call mptest_fnc_machineId; // "client:Zorn#Xk3fQa"
*
* Public: No
*/

if !( isNil "mptest_machine" ) exitWith { mptest_machine };

if !( hasInterface ) exitWith {
    mptest_machine = ["hc", "server"] select isServer;
    mptest_machine
};

private _uid = getPlayerUID player;
private _hash = ( (hashValue _uid) splitString "+/=" ) joinString "";
private _name = ( profileName splitString "|#: " ) joinString "_";
private _id = format ["%1:%2#%3", ["client", "host"] select isServer, _name, _hash select [0, 6]];

// before the player exists the UID is empty: no hash, and don't keep that id
if ( _uid isEqualTo "" ) exitWith { format ["%1:%2", ["client", "host"] select isServer, _name] };
mptest_machine = _id;

_id
