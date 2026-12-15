/*
* Author: Zorn
* One test of the list (mptest_fnc_tests) by its id. The list is built once per machine.
*
* Arguments:
* 0: Test id, "" for the whole list <STRING> (default: "")
*
* Return Value:
* Test <HASHMAP> (empty when unknown), or every test <ARRAY>
*
* Example:
* "R03" call mptest_fnc_test;
*
* Public: No
*/

params [ ["_id", "", [""]] ];

if ( isNil "mptest_testList" ) then { mptest_testList = call mptest_fnc_tests };
if ( _id isEqualTo "" ) exitWith { mptest_testList };

mptest_testList param [mptest_testList findIf { (_x get "id") isEqualTo _id }, createHashMap]
