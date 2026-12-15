/*
* Author: Zorn
* The tests: the one source for the player tasks, the checklist and the report.
* Texts are stringtable keys (STR_mptest_<id>_...), so every player reads their own language.
* Ids are one letter and two digits, and are the test ids of the log lines. Don't reuse an id for another test.
* A test is a hash map:
*   id, title                  (needed)
*   task       false: no player task, the automatic checks do it (default: true)
*   group      key of the group the task belongs to
*   type       task icon (Task Framework)
*   why, who   why we test this, who is needed
*   steps      [[key], ...] done by the player, or [key, "server"/"client", {condition}]: the game detects it.
*              The condition gets [times of the detected steps] and runs on the server or on every client
*   expected   what should happen
*   question, answers  asked of the players: [[code, key, "PASS"/"FAIL"], ...]; without answers the game decides alone
*   reports    how many players have to say that it works (default: 1)
*   target     {object or position} of the task
*   links      [[key, expression], ...] in the text
*
* Arguments:
* None
*
* Return Value:
* Tests <ARRAY>
*
* Example:
* call mptest_fnc_tests;
*
* Public: No
*/

#define GETTING_STARTED "STR_mptest_group_start"
#define EXAMPLE "STR_mptest_group_example"
#define YES_NO [["works", "STR_mptest_ui_works", "PASS"], ["broken", "STR_mptest_ui_broken", "FAIL"]]

// a teleport link: [text, expression]
private _fnc_go = { [format ["STR_mptest_go_%1", _this], format ["[""%1""] call mptest_fnc_teleport", _this]] };

private _fnc_test = {
    params ["_id", "_group", "_type", "_steps", ["_more", []]];
    private _test = createHashMapFromArray [
        ["id", _id], ["group", _group], ["type", _type], ["steps", _steps],
        ["title", format ["STR_mptest_%1_title", _id]],
        ["why", format ["STR_mptest_%1_why", _id]],
        ["who", format ["STR_mptest_%1_who", _id]],
        ["expected", format ["STR_mptest_%1_expected", _id]]
    ];
    _test merge [createHashMapFromArray _more, true];
    _test
};

[
    ["E01", GETTING_STARTED, "wait", [
        ["STR_mptest_E01_1", "client", { missionNamespace getVariable ["mptest_checksDone", false] }]
    ]] call _fnc_test,

    // the game decides alone
    ["X01", EXAMPLE, "walk", [
        ["STR_mptest_X01_1", "client", { !isNil "mptest_flag" && { player distance mptest_flag < 5 } }]
    ], [
        ["target", { missionNamespace getVariable ["mptest_flag", objNull] }],
        ["links", ["flag" call _fnc_go]]
    ]] call _fnc_test,

    // the game detects the first step, two players judge the result
    ["X02", EXAMPLE, "meet", [
        ["STR_mptest_X02_1", "client", { !isNil "mptest_flag" && { player distance mptest_flag < 5 } }],
        ["STR_mptest_X02_2"]
    ], [
        ["reports", 2],
        ["question", "STR_mptest_X02_question"],
        ["answers", YES_NO],
        ["target", { missionNamespace getVariable ["mptest_flag", objNull] }],
        ["links", ["flag" call _fnc_go]]
    ]] call _fnc_test
]
