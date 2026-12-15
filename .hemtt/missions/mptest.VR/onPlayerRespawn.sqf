// MP test, every player after a respawn. CHANGE: give back what the player needs (radios, items, actions).
["E01", "INFO", format ["respawn | %1 at %2", name player, (getPosATL player) apply { round _x }]] call mptest_fnc_log;
