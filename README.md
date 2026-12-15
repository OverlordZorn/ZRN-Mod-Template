# Overlord Zorns Personal Mod Template

Here I maintain a personal, basic mod framework.

Feel free to create a PR if you see something missing!

## This Arma3 Mod Template comes with:

- MAIN ADDON
  - Has a set of my personal macros. Some are somewhat duplicate from cba, but i already got used to them. Feel free to use them or not.

- DEFAULT ADDON - new addons are created with `tools\new-addon.bat` from [ZRN-Mod-Template-Default-Addon](https://github.com/CVO-Org/ZRN-Mod-Template-Default-Addon)
  - Basic CfgFunctions Setup
    - example `fn_example.sqf` function
  - Basic CBA XEH Setup
    - example `XEH_preInit.sqf` with CBA Addon Option Template

- INCLUDE Folder
  - CBA Macros and Stuff
  - ACE3 Macros and Stuff
  - some A3 GUI Stuff

- HEMTT
  - hemtt's project.toml
  - hemtt's launch.toml
    - Editor Test Mission `test.VR` to be used with `hemtt launch test`: the map's task list says what to look at, and takes your answer and a note
    - Multiplayer Test Mission `mptest.VR`: the same task list for several players, and a round that runs by itself, see [Testing](#testing)
  - hemtt's lints.toml

- GITHUB - every workflow is a thin wrapper around the central [A3-AZ/a3_workflows](https://github.com/A3-AZ/a3_workflows) (`@v1`), so fixes arrive without a template sync
<!-- workshop-skip -->
  - they are skipped in this template repository itself (`if: github.repository != 'OverlordZorn/ZRN-Mod-Template'`) and run in every mod created from it
<!-- /workshop-skip -->
  - `Release: Draft Changelog` - drafts the next release (`v$NEXT_PATCH_VERSION`) from merged PRs, sorted by their `pr/*` labels (config: `.github\release-drafter.yml`)
  - `Validate: PR Label` - every PR needs at least one label (so the drafter can sort it)
  - `Release: Steam` - (disabled by default, see comments in the file) - calls the central [`release_steam`](https://github.com/A3-AZ/a3_workflows/tree/main/release_steam) workflow
    - pre-releases update the DEV Workshop item, full releases the STABLE item (and the DEV item, so it never falls behind)
    - sets MAJOR.MINOR.PATCH in `script_version.hpp` from the release tag
    - sets `_DEV_VERSION_` in `addons\main\debug_mode.hpp` to `1` (dev) or `0` (stable)
    - creates `meta.cpp`, builds via hemtt and attaches the .zip to the Github Release
    - Updates the existing Steam Workshop item, using the release notes as changelog; title, and if present `.steam\description.md` / `.steam\preview.png`, are synced to the Workshop page
      - `.steam\dev\description.md` / `.steam\dev\preview.png` override them for the DEV item - delete a file to leave that field untouched on Steam
      - Requires Steam Account that Owns Arma3. It is strongly advised to aquire a secondary account if you wish to use the release->Steamworkshop feature
    - optionally announces the release on Discord ("<mod-name> Stable/Dev got updated - Version 1.2.3.") once the upload succeeded, to up to two webhooks (`DISCORD_WEBHOOK_URL`, `DISCORD_WEBHOOK_URL_EXTENDED`)
    - optionally binarizes the models with Arma 3 Tools (`ARMA3_TOOLS_URL` secret)
  - `Validate: HEMTT` / `Validate: Config` / `Validate: Stringtable` - on push & PR: `hemtt check`, config style (tabs, brackets, class formatting), stringtable rules
  - `Update: Translation Issue` - on stringtable changes, keeps a "Translations" issue updated with the `hemtt localization coverage` report (creates the issue if needed)
  - `Sync: Labels` - run manually, applies the labels from `.github\labels.yml` to the repo (optionally removes all unlisted labels)

- TOOLS
  - `new-addon.bat` / `new-addon.ps1` - creates a new addon from the default addon, see [Per New Addon](#per-new-addon)
  - `autotest.ps1` - runs the automated tests of `autotest.VR` in the game and reports the result
  - `mptest-local.ps1` - multiplayer test on one PC: a dedicated server and two clients, without anyone at the game
  - `mptest-pack.ps1` - packs `mptest.VR` into a PBO for a dedicated server
  - `mptest-report.ps1` - reads the test results and answers from the RPTs of the server and all players
  - `readme-workshop.bat` / `readme-workshop.ps1` - converts `README.md` into a Steam Workshop description, see [Steam Workshop Description](#steam-workshop-description)

- Automated Version Bumping
  - BUILD on `hemtt build`, including `hemtt launch`
  - MAJOR.MINOR.PATCH from the release tag when releasing through the github action



## TESTING

| Mission | For | Start |
|---|---|---|
| `autotest.VR` | everything a machine can decide | `.\tools\autotest.ps1` |
| `test.VR` | what one person has to see, hear or click | `hemtt launch test`, then Map > Tasks |
| `mptest.VR` | dedicated server, late joiners, several players | `.\tools\mptest-local.ps1`, or with players: `.\tools\mptest-pack.ps1` |

The tasks of `test.VR` and `mptest.VR` are in `functions\fn_tests.sqf`, their texts in `stringtable.xml`. Both come with a small example around a flag: search for `CHANGE`. The `framework` folder is the same in both and stays as it is.

Read your answers after a look around with `.\tools\mptest-report.ps1 -Mission test.VR`.

The skills [`arma3-autotest` and `arma3-mp-test`](https://github.com/OverlordZorn/zorns-arma3-skills) for Claude Code explain how to write and run the tests.

## HOW TO SETUP

### Once Per Mod

#### Use VSCode Find and Replace across the whole repository
1. replace PLACEHOLDER: `~MAINPREFIX~` with desired MAINPREFIX, example: `x`
2. replace PLACEHOLDER: `~PREFIX~` with desired PREFIX, example `ABE`

#### Update the following files according to your needs
1. `mod.cpp`
2. `.hemtt\project.toml`

#### Update the Main Addon
1. Check `$PBOPREFIX$`
2. Update `addons\main\script_mod.hpp`
3. Update `addons\main\script_version.hpp` when needed
4. Update `addons\main\config.cpp`
5. Update `addons\main\stringtable.xml` - `author` and `url` are used by every addon's `CfgPatches` via `ECSTRING(main,author)` / `ECSTRING(main,url)`

#### Github Repo
1. Add the `pr/*` labels (needed by `Release: Draft Changelog` and `Validate: PR Label`): Actions tab -> `Sync: Labels` -> Run workflow
   - first run with `Dry run` ticked to see what would change
   - set `remove_unlisted: true` in `.github\labels.yml` to also remove githubs default labels
2. Optional: set up and enable `.github\workflows\release_steam.yml` (Steam / Discord)
   - fill in or delete `.steam\description.md`, `.steam\preview.png` and `.steam\dev\` - every release overwrites the Workshop description and preview with them

### Per New Addon

#### Run the new addon script
Double-click `tools\new-addon.bat`, or run it from a terminal in the repository root (e.g. in VSCode):

```
tools\new-addon.bat
```

It asks for:
1. the addon name, like `common` or `my_addon` - only lowercase letters, digits and `_`
2. the display name (`COMPONENT_BEAUTIFIED`), suggested from the addon name
3. the author, suggested from your git user name

`MAINPREFIX` and `PREFIX` are read from `.hemtt\project.toml`, so the mod has to be set up first.
The script downloads the default addon from [ZRN-Mod-Template-Default-Addon](https://github.com/CVO-Org/ZRN-Mod-Template-Default-Addon) (branch `main`), so every mod starts from the same default, fills it in and creates `addons\<name>`. Nothing outside that folder is touched.

Options:
- `-Name`, `-DisplayName`, `-Author` - skip the questions, e.g. `tools\new-addon.bat -Name my_addon -DisplayName "My Addon" -Author "Zorn"`
- `-TemplateDir <path>` - use a local template folder instead of downloading it
- `-TemplateRepo <owner/repo>` / `-TemplateRef <branch or tag>` - download the template from somewhere else

#### Then
1. Update `addons\<name>\config.cpp` - `requiredAddons[]`, `units[]`, `weapons[]` and other entries where needed
2. Start building your mod
   1. Dont forget to remove fn_example.

#### Changing the default addon
The default addon lives in the `addon` folder of [ZRN-Mod-Template-Default-Addon](https://github.com/CVO-Org/ZRN-Mod-Template-Default-Addon). Its placeholders are `{{MAINPREFIX}}`, `{{PREFIX}}`, `{{ADDON}}`, `{{ADDON_BEAUTIFIED}}` and `{{AUTHOR}}`. Changes are used by every mod as soon as they are merged into its `main`.

### Steam Workshop Description
Double-click `tools\readme-workshop.bat`, or run it from a terminal in the repository root:

```
tools\readme-workshop.bat
```

It converts `README.md` into `README_workshop.txt`, written in the BBCode the Steam Workshop description uses. Copy its content into the description of the workshop item.
- Headings, bold / italic / strikethrough, links, images, lists, code blocks, quotes, GitHub alerts (`> [!IMPORTANT]`), tables and horizontal rules are converted.
- Relative links and images point to the GitHub repository (from the `origin` remote) on branch `main`.
- Images Steam can't show (SVG, like shields.io badges) are replaced by their alt text, so a badge link stays a link.
- Lines of a paragraph are joined, like GitHub shows them. `-KeepLineBreaks` keeps every line break.
- Steam descriptions are limited to 8000 characters, the script warns when the result is longer.

Parts of the readme can be left out or added only for the workshop:
```
<!-- workshop-skip -->
## Building from source
Only shown on GitHub.
<!-- /workshop-skip -->

<!-- workshop-only Only shown on the workshop, like a link back to the [GitHub Repository](https://github.com/...) -->
```

Options:
- `-Path <readme>` / `-OutFile <file>` - convert another file, like an addon's readme
- `-Repo <owner/repo>` / `-Branch <branch>` - where relative links point to

## How to install Hemtt
`winget install BrettMayson.HEMTT` to install.

### Update Hemtt
`winget upgrade BrettMayson.HEMTT` to update.

### Install Winget
https://learn.microsoft.com/en-us/windows/package-manager/winget/
