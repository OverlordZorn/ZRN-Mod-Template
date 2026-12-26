/*
* Author: Zorn
* Runs the tests of every suite and writes the result. Scheduled only.
*
* A suite is a function in description.ext >> CfgFunctions >> autotest_suite that returns its tests:
*   [ [name <STRING>, code <CODE>, timeout in s <NUMBER> (default: 120), needs the tests before it <BOOL> (default: false)], ... ]
* Every test runs in its own spawned script and gets the suite's context hashmap: params ["_ctx"].
* A test that throws a script error or runs past its timeout fails; the next test still runs.
*
* Test ids are numbered by order: T<suite>.<test>, zero-padded to the number of suites and to the
* largest number of tests in one suite (T1.02, T12.7). The last line is the one tools\autotest.ps1 looks for:
* "[ AUTOTEST ] [ DONE  ] 10 / 12 successful - failed: 1 - skipped: 1"
*
* Single tests are chosen by their id ("T1.37"). A test that reads the context (_ctx get) or has true as its 4th entry
* needs what the tests before it did: all earlier tests of its suite run first.
*
* A partial run (only some suites or tests) keeps the ids of a full run: they count every suite and test, run or not.
* Its INIT line starts with "PARTIAL run" and its DONE line ends with " - partial: <suites and tests>", so a partial
* PASSED never reads like a full one. A name that is no suite, or an id that is no test, counts as a failed test.
*
* Arguments:
* 0: Only these suites and test ids <ARRAY of STRINGs> (default: [] = all)
*
* Return Value:
* Failed tests <NUMBER> (-1 when there were no tests)
*
* Example:
* [] spawn autotest_fnc_runAll;
* [["queue"]] spawn autotest_fnc_runAll;
* [["T1.37"]] spawn autotest_fnc_runAll;
*
* Public: No
*/

params [ ["_only", [], [[]]] ];

// ---------------------------------------------------------------- collect the tests (runs nothing yet)
// every suite, also those that won't run: their order and size give the same ids as in a full run
private _all = [];
{
    {
        private _name = configName _x;
        private _tests = [] call ( missionNamespace getVariable ["autotest_suite_fnc_" + _name, {}] );
        if ( isNil "_tests" || { !(_tests isEqualType []) } ) then { _tests = [] };
        _all pushBack [_name, _tests, count _all + 1];
    } forEach ( "true" configClasses _x );
} forEach ( "true" configClasses (missionConfigFile >> "CfgFunctions" >> "autotest_suite") );

// id widths: by the number of suites and the largest suite - of all suites, run or not
private _most = 1;
{ _most = _most max count (_x select 1) } forEach _all;
private _widthSuite = count str (count _all max 1);
private _widthTest  = count str _most;
private _pad = {
    params ["_number", "_width"];
    private _text = str _number;
    while { count _text < _width } do { _text = "0" + _text };
    _text
};

// ---------------------------------------------------------------- choose: whole suites by name, single tests by id
private _names = _all apply { _x select 0 };
private _partial = _only isNotEqualTo [];
private _chosen = createHashMap; // suite number -> indices of its tests to run
private _label = [];             // what was chosen, for the INIT and DONE lines
private _unknown = [];
private _notes = [];

{
    private _entry = _x;
    private _suiteIndex = _names findIf { _x == _entry };

    if ( _suiteIndex >= 0 ) then {
        private _tests = _all select _suiteIndex select 1;
        private _indices = [];
        { _indices pushBack _forEachIndex } forEach _tests;
        _chosen set [_suiteIndex + 1, _indices];
        _label pushBackUnique (_names select _suiteIndex);
        continue;
    };

    // T<suite>.<test>, the padding doesn't matter: T1.5 is T01.05
    private _numbers = if ( _entry regexMatch "t\d+\.\d+" ) then { (_entry splitString "tT.") apply { parseNumber _x } } else { [0, 0] };
    _numbers params ["_suiteNumber", "_testNumber"];
    private _tests = if ( _suiteNumber > 0 && { _suiteNumber <= count _all } ) then { _all select (_suiteNumber - 1) select 1 } else { [] };
    if ( _testNumber < 1 || { _testNumber > count _tests } ) then { _unknown pushBack _entry; continue };

    private _id = format ["T%1.%2", [_suiteNumber, _widthSuite] call _pad, [_testNumber, _widthTest] call _pad];
    _label pushBackUnique _id;
    private _indices = _chosen getOrDefault [_suiteNumber, []];
    _indices pushBackUnique (_testNumber - 1);

    // does it build on the tests before it?
    (_tests select (_testNumber - 1)) params ["", ["_code", {}, [{}]], "", ["_needsEarlier", false, [false]]];
    if ( _testNumber > 1 && { _needsEarlier || { "_ctx get" in toString _code } } ) then {
        for "_i" from 0 to (_testNumber - 2) do { _indices pushBackUnique _i };
        _notes pushBack format ["%1 needs the tests before it: they run too", _id];
    };
    _chosen set [_suiteNumber, _indices];
} forEach _only;

// [name, tests, suite number, indices of the tests to run]
private _suites = _all apply {
    _x params ["_name", "_tests", "_number"];
    private _indices = _chosen getOrDefault [_number, []];
    if !( _partial ) then { { _indices pushBack _forEachIndex } forEach _tests };
    [_name, _tests, _number, _indices]
};
if ( _partial ) then { _suites = _suites select { (_x select 2) in _chosen } };

private _total = 0;
{ _total = _total + count (_x select 3) } forEach _suites;

// between tests, lines are headed AUTOTEST
autotest_currentId = nil;

private _ran = _label joinString ", ";
if ( _partial ) then {
    [format ["PARTIAL run: %1 of %2 suites (%3), total of %4 tests | %5", count _suites, count _all, _ran, _total, [] call autotest_fnc_banner], false, "INIT"] call autotest_fnc_log;
} else {
    [format ["%1 suites, total of %2 tests | %3", count _suites, _total, [] call autotest_fnc_banner], false, "INIT"] call autotest_fnc_log;
};

{ [_x] call autotest_fnc_log } forEach _notes;

{
    [format ["no suite or test '%1' - the suites are: %2", _x, _names joinString ", "], true] call autotest_fnc_log;
} forEach _unknown;

{
    if ( (_x select 1) isEqualTo [] ) then {
        [format ["suite '%1' has no tests (it must return an array of tests)", _x select 0], true] call autotest_fnc_log;
    };
} forEach _suites;

// ---------------------------------------------------------------- run them
private _counts = createHashMapFromArray [ ["PASSED", 0], ["FAILED", 0], ["SKIPPED", 0] ];

// progress on screen, so a long test doesn't look like a hang: a chat line when a test starts and ends (failures
// already chat through autotest_fnc_log), and a hint that counts the seconds while it runs. The RPT stays the same.
private _number = 0;
private _progress = {
    params ["_id", "_name", "_seconds"];
    hintSilent format ["Autotest\n\nTest %1 of %2 - %3\n%4\n\nrunning for %5 s", _number, _total, _id, _name, _seconds];
};

{
    _x params ["_suite", "_tests", "_index", "_indices"];
    private _suiteNumber = [_index, _widthSuite] call _pad;
    private _ctx = createHashMapFromArray [ ["suite", _suite] ];

    {
        if !( _forEachIndex in _indices ) then { continue };
        _x params [ ["_name", "", [""]], ["_code", {}, [{}]], ["_timeout", 120, [0]] ];

        autotest_currentId = format ["T%1.%2", _suiteNumber, [_forEachIndex + 1, _widthTest] call _pad];
        autotest_checks = [];
        autotest_testFinished = false;
        private _start = diag_tickTime;
        [_name, false, "BEGIN"] call autotest_fnc_log;
        _number = _number + 1;
        systemChat format ["[ %1 ] (%2/%3) %4", autotest_currentId, _number, _total, _name];
        [autotest_currentId, _name, 0] call _progress;

        // own script: a script error or a hang ends only this test
        private _handle = [_ctx, _code] spawn {
            params ["_ctx", "_code"];
            [_ctx] call _code;
            autotest_testFinished = true;
        };
        private _end = _start + _timeout;
        private _shown = 0;
        waitUntil {
            uiSleep 0.05;
            private _seconds = floor (diag_tickTime - _start);
            if ( _seconds > _shown ) then {
                _shown = _seconds;
                [autotest_currentId, _name, _seconds] call _progress;
            };
            scriptDone _handle || { diag_tickTime > _end }
        };

        private _note = "";
        if !( scriptDone _handle ) then {
            terminate _handle;
            _note = format ["timeout after %1 s", _timeout];
        } else {
            if !( autotest_testFinished ) then { _note = "aborted - script error?" };
        };

        private _passed  = { _x isEqualTo "PASS" } count autotest_checks;
        private _failed  = { _x isEqualTo "FAIL" } count autotest_checks;
        private _skipped = { _x isEqualTo "SKIP" } count autotest_checks;

        private _result = call {
            if ( _note isNotEqualTo "" || { _failed > 0 } ) exitWith { "FAILED" };
            if ( _skipped > 0 ) exitWith { "SKIPPED" };
            if ( _passed > 0 ) exitWith { "PASSED" };
            _note = "no checks";
            "FAILED"
        };
        _counts set [_result, (_counts get _result) + 1];

        private _detail = [
            format [" (%1/%2 checks, %3 s%4)", _passed, _passed + _failed, round (diag_tickTime - _start), ["", " - " + _note] select (_note isNotEqualTo "")],
            ""
        ] select (_result isEqualTo "SKIPPED");
        [format ["Result: %1%2", _result, _detail], _result isEqualTo "FAILED", "END"] call autotest_fnc_log;
        if ( _result isNotEqualTo "FAILED" ) then { systemChat format ["[ %1 ] %2%3", autotest_currentId, _result, _detail]; };
    } forEach _tests;
} forEach _suites;

autotest_currentId = nil;

// a name that is no suite or test counts as a failed test: what it was meant to test did not run
private _failedTests = (_counts get "FAILED") + count _unknown;
private _done = format ["%1 / %2 successful - failed: %3 - skipped: %4%5",
    _counts get "PASSED", _total, _failedTests, _counts get "SKIPPED",
    ["", " - partial: " + _ran] select _partial
];
[_done, true, "DONE"] call autotest_fnc_log;
hint _done;

[_failedTests, -1] select (_total isEqualTo 0)
