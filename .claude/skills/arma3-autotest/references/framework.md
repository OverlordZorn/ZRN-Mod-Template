# Framework reference

All functions are mission functions (`description.ext` >> `CfgFunctions` >> `autotest`), files in `autotest.VR\autotest\`.

## Suites and tests

A **suite** is a function in `CfgFunctions` >> `autotest_suite`, file `tests\fn_<name>.sqf`. It **returns its tests** and runs nothing itself:

```sqf
// tests\fn_queue.sqf
[
    ["Fill through the processing queue", {
        params ["_ctx"];
        ...checks...
    }],
    ["Wireframes cleared after the fill", {
        params ["_ctx"];
        ...
    }, 30]                                  // optional timeout in s (default: 120)
]
```

- A **test** is `[name, code, timeout]`. It holds any number of **checks**. Result: FAILED if any check failed (or it threw, timed out, or had no checks), else SKIPPED if it skipped, else PASSED.
- `_ctx` is a hashmap shared by the tests of one suite (`_ctx get "suite"` is the suite name): set up in one test, use in the next.
- Every test runs in its own spawned script: a script error or a hang ends only that test. Its END line then says `aborted - script error?` or `timeout after N s`.
- Tests run scheduled, on the server, in singleplayer preview - so there is a player too (`hasInterface` is true).

```cpp
class autotest_suite {
    class suites {
        file = "tests";
        class addon {};      // T1
        class queue {};      // T2
        class dialog {};     // T3
    };
};
```

## Ids

`T<suite>.<test>`, numbered by order: the suite's place in `description.ext`, the test's place in its suite. Zero-padded: the suite number to the number of suites, the test number to the largest number of tests in one suite (`T1.02`, `T12.7`). New tests go at the end of their suite and new suites at the end of the list, so existing ids stay the same.

## Functions

| Function | Arguments | Returns | Notes |
|---|---|---|---|
| `autotest_fnc_check` | name `<STRING>`, passed `<BOOL>`, detail `<ANY>` (optional) | passed | A non-bool `passed` counts as FAIL (params type check logs an error). |
| `autotest_fnc_checkEqual` | name, got, expected | passed | `isEqualTo`; a failure writes `got X, expected Y`. |
| `autotest_fnc_skip` | reason `<STRING>` | - | Marks the test skipped; leave the test right after (`exitWith`). |
| `autotest_fnc_waitFor` | condition `<CODE>`, timeout s `<NUMBER>` (10), args (`[]`) | condition met | `uiSleep` + `diag_tickTime`, so it keeps going while paused. |
| `autotest_fnc_log` | line `<STRING>`, to chat `<BOOL>` (false), tag `<STRING>` ("") | - | A message in the running test; the tags are the framework's. |
| `autotest_fnc_banner` | - | environment `<STRING>` | Game version, terrain, common mods. Part of the INIT line. |
| `autotest_fnc_runAll` | only these suites `<ARRAY>` (`[]` = all) | failed tests, -1 if none | Collects the tests of all suites first (for the total and the ids), then runs the chosen ones. |

## Output

RPT lines, in two fixed-width columns - the test id (or `AUTOTEST` outside a test), then a tag for the framework's lines or an indented message:

```
[ AUTOTEST ] [ INIT  ] 2 suites, total of 6 tests | 2.22.154089 | vr | CBA, ACE, ZEN
[ T1.1     ] [ BEGIN ] CfgPatches of the mod
[ T1.1     ]     PASS ZEIC_main exists
[ T1.1     ]     FAIL needs CBA | got false, expected true
[ T1.1     ] [ END   ] Result: FAILED (2/3 checks, 0 s)
[ T2.2     ] [ BEGIN ] skipped
[ T2.2     ]     SKIP GM not loaded
[ T2.2     ] [ END   ] Result: SKIPPED
[ AUTOTEST ] [ DONE  ] 3 / 6 successful - failed: 2 - skipped: 1
[ AUTOTEST ]     suites done - closing the editor
```

- Chat shows FAIL lines, failed END lines and the DONE line; the hint shows the DONE line.
- The runner prints, without `-Full`, the AUTOTEST lines and every line of a test that did not pass. It adds `Error in expression` blocks and `Updating base class` lines from the mod's prefix; either turns the verdict to FAILED.
- Without a DONE line the tests did not finish (the run hung past the runner's timeout, or the mission never started).
- A partial run (`runAll` with a list, or the runner's `-Suite`, which goes through the mission's `suites.txt`) keeps the ids of a full run and marks itself: `[ INIT  ] PARTIAL run: 1 of 11 suites (cough), total of 3 tests | ...` and `[ DONE  ] 3 / 3 successful - failed: 0 - skipped: 0 - partial: cough`. A name that is no suite is logged and counts as a failed test.
