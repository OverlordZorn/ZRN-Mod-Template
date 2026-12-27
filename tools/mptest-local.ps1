<#
.SYNOPSIS
    Multiplayer test on this PC, unattended: one local dedicated server and two game clients run the scenario of the
    mission .hemtt\missions\mptest.<world>, then the RPTs of all three are evaluated.

.DESCRIPTION
      1. builds the mod (hemtt build, no file patching: the file-patching junction of other checkouts doesn't matter),
      2. packs the mission with scenario.txt (tools\mptest-pack.ps1 -Scenario) into the game's MPMissions folder,
      3. starts the game as a dedicated server (arma3_x64.exe -server) in LAN mode and lets it run without players,
      4. starts client 1 and client 2 when the mission asks for them (fn_scenario.sqf), client 2 joins in progress;
         "STOP client2" closes one again, for a player who leaves,
      5. waits for the end of the scenario, closes the processes it started - no others - and removes the mission PBO,
      6. collects the RPTs in .hemttout\mptest-local\<time>\ and runs tools\mptest-report.ps1 on them.

    Both clients use the same Steam account. That works because the server runs with loopback = 1, kickDuplicate = 0 and
    BattlEye off; nobody outside this PC can join. Each client has its own profile and settings in the run folder, the
    game's own profile and Arma3.cfg stay as they are. Steam must be running.

    One Arma at a time: the script refuses to start while a game, a server or a local Ollama model runs.
    Exit code 0: the scenario finished, every check passed, no script errors. Otherwise 1.

.EXAMPLE
    .\tools\mptest-local.ps1
    .\tools\mptest-local.ps1 -NoBuild
    .\tools\mptest-local.ps1 -StopAt 'EMPTY checked'    # short round: ends at this line of the scenario
    .\tools\mptest-local.ps1 -KeepOpen                  # look around afterwards; Enter closes everything
#>
param(
    # Use the last build (.hemttout\build) instead of building.
    [switch] $NoBuild,
    # Short round: ends as soon as the scenario tells the runner this line (fn_scenario.sqf, _fnc_runner).
    [string] $StopAt = '',
    # Words for the mission (scenario.txt, mptest_options): switches for extra or single parts of the scenario.
    [string[]] $Options = @(),
    # Leave server and clients running after the scenario until Enter is pressed.
    [switch] $KeepOpen,
    # Give up after this many minutes (from the start of the server).
    [int] $TimeoutMinutes = 35,
    [int] $Port = 2402,
    # Workshop IDs to load besides this mod. CBA_A3 = 450814997, ACE3 = 463939057, ACRE2 = 751965892, ZEN = 1779063631.
    [string[]] $Workshop = @('450814997'),
    # Don't check for a loaded Ollama model.
    [switch] $NoGpuCheck
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

# ---------------------------------------------------------------- may Arma run now?
$games = @(Get-Process arma3, arma3_x64, arma3server, arma3server_x64, arma3diag_x64 -ErrorAction SilentlyContinue)
if ($games) { throw "Not starting: Arma 3 is running ($(($games | ForEach-Object { "$($_.Name) pid $($_.Id)" }) -join ', '))" }
# radio mods talk to one TeamSpeak client: with two games on one PC that mixes up the players
if ($Workshop -contains '751965892' -and (Get-Process ts3client_win64, ts3client_win32 -ErrorAction SilentlyContinue)) {
    throw 'Not starting: TeamSpeak is running. Close it first - its ACRE2 plugin would connect to one of the clients.'
}
if (-not (Get-Process steam -ErrorAction SilentlyContinue)) { throw 'Not starting: Steam is not running' }
if (-not $NoGpuCheck -and (Get-Command ollama -ErrorAction SilentlyContinue)) {
    $ErrorActionPreference = 'Continue'
    $models = @(try { & ollama ps 2>$null | Select-Object -Skip 1 | Where-Object { "$_".Trim() } } catch { })
    $ErrorActionPreference = 'Stop'
    if ($models) { throw "Not starting: a local Ollama model is loaded and holds the GPU ($($models -join '; '))" }
}

# ---------------------------------------------------------------- the game and the mods
$armaDir = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\bohemia interactive\arma 3' -ErrorAction SilentlyContinue).main
if (-not $armaDir) { throw 'Arma 3 not found in the registry' }
$armaExe = Join-Path $armaDir 'arma3_x64.exe'
if (-not (Test-Path -LiteralPath $armaExe)) { throw "Not found: $armaExe" }

$workshopDir = Join-Path (Split-Path (Split-Path $armaDir -Parent) -Parent) 'workshop\content\107410'
$mods = @($Workshop | ForEach-Object { Join-Path $workshopDir $_ })
foreach ($mod in $mods) { if (-not (Test-Path -LiteralPath $mod)) { throw "Workshop mod not installed: $mod" } }

$buildDir = Join-Path $root '.hemttout\build'
if (-not $NoBuild) {
    Push-Location $root
    try { & hemtt build } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { throw 'hemtt build failed' }
}
if (-not (Test-Path -LiteralPath (Join-Path $buildDir 'addons'))) { throw "No build in $buildDir" }
$mods += $buildDir

# ---------------------------------------------------------------- run folder: configs, profiles, RPTs
$run = Join-Path $root ('.hemttout\mptest-local\' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
New-Item -ItemType Directory -Force -Path $run | Out-Null
$ascii = New-Object Text.ASCIIEncoding

& (Join-Path $PSScriptRoot 'mptest-pack.ps1') -Destination $run -Scenario -Options $Options
if (-not $?) { throw 'Packing the mission failed' }
$packed = @(Get-ChildItem -LiteralPath $run -Filter 'mptest.*.pbo')[0]
$world = $packed.BaseName.Split('.')[-1]
# own name, so a mission somebody put there is never touched
$missionName = "mptest_local_$PID.$world"
$missionPbo = Join-Path $armaDir "MPMissions\$missionName.pbo"

[IO.File]::WriteAllText((Join-Path $run 'server.cfg'), @"
hostname = "MP test on this PC";
maxPlayers = 4;
loopback = 1;           // LAN mode: several games of one PC may join, nobody from outside
kickDuplicate = 0;      // both clients use the same Steam account
BattlEye = 0;
verifySignatures = 0;   // the build isn't signed
allowedFilePatching = 0;
persistent = 1;         // needed for -autoInit, and the mission keeps running without players
skipLobby = 1;          // no role selection: the first free slot
disableVoN = 1;
statisticsEnabled = 0;
class Missions {
    class MPTest {
        template = "$missionName";
        difficulty = "Regular";
    };
};
"@, $ascii)

function Write-ClientConfig([string] $file, [int] $x) {
    [IO.File]::WriteAllText($file, @"
language="English";
winX=$x;
winY=40;
winWidth=960;
winHeight=540;
winDefWidth=960;
winDefHeight=540;
fullScreenWidth=960;
fullScreenHeight=540;
renderWidth=960;
renderHeight=540;
displayMode=0;
vsync=0;
multiSampleCount=1;
particlesQuality=0;
cloudsQuality=0;
pipQuality=0;
dynamicLightsQuality=0;
PPAA=0;
ppSSAO=0;
ppCaustics=0;
"@, $ascii)
}

$started = New-Object System.Collections.Generic.List[object]
function Start-Arma([string] $name, [string] $exe, [string[]] $arguments) {
    $profiles = Join-Path $run $name
    New-Item -ItemType Directory -Force -Path $profiles | Out-Null
    $all = @("`"-profiles=$profiles`"", "-name=mptest_$name", "`"-mod=$($mods -join ';')`"", "-port=$Port", '-showScriptErrors', '-noSplash', '-world=empty') + $arguments
    $process = Start-Process -FilePath $exe -ArgumentList $all -WorkingDirectory $armaDir -PassThru
    $started.Add([pscustomobject]@{ Name = $name; Process = $process; Profiles = $profiles })
    Write-Host "$(Get-Date -Format HH:mm:ss) started $name (pid $($process.Id))"
}
function Start-Client([int] $number) {
    $config = Join-Path $run "client$number.cfg"
    Write-ClientConfig $config (10 + ($number - 1) * 980)
    Start-Arma "client$number" $armaExe @("`"-cfg=$config`"", '-connect=127.0.0.1', '-window', "-posX=$(10 + ($number - 1) * 980)", '-posY=40', '-noPause', '-noSound', '-skipIntro')
}

# a running game keeps its RPT open: read it shared
function Read-Shared([string] $file) {
    $stream = New-Object IO.FileStream($file, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
    $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}
function Get-Rpt($entry) {
    Get-ChildItem -LiteralPath $entry.Profiles -Filter '*.rpt' -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
}

# ---------------------------------------------------------------- the round
$problem = ''
try {
    Copy-Item -LiteralPath $packed.FullName -Destination $missionPbo -Force
    # no -ip=127.0.0.1: server and client would then share UDP port <Port + 2>, and the client never gets an answer
    Start-Arma 'server' $armaExe @("`"-config=$(Join-Path $run 'server.cfg')`"", '-server', '-autoInit')

    $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
    $shown = 0
    $stopped = @()
    while ($true) {
        Start-Sleep -Seconds 2
        $rpt = Get-Rpt $started[0]
        $lines = @()
        if ($rpt) { $lines = @([regex]::Matches((Read-Shared $rpt.FullName), '\[MPTEST_RUNNER\] ([^\r\n]+)') | ForEach-Object { $_.Groups[1].Value.Trim() }) }
        $finished = $false
        while ($shown -lt $lines.Count) {
            $line = $lines[$shown]
            $shown++
            if ($line -match '^START client(\d)$') { Start-Client ([int] $Matches[1]) }
            elseif ($line -match '^STOP (client\d)$') {
                # leaves on purpose: the end of its process is no problem then
                $entry = $started | Where-Object { $_.Name -eq $Matches[1] }
                if ($entry -and -not $entry.Process.HasExited) {
                    $stopped += $entry.Name
                    [void] $entry.Process.CloseMainWindow()
                    if (-not $entry.Process.WaitForExit(15000)) { $entry.Process.Kill(); [void] $entry.Process.WaitForExit(10000) }
                    Write-Host "$(Get-Date -Format HH:mm:ss) closed $($entry.Name) (pid $($entry.Process.Id)), asked by the scenario"
                }
            }
            elseif ($line -eq 'DONE' -or ($StopAt -ne '' -and $line -eq $StopAt)) { $finished = $true }
        }
        if ($finished) { break }

        $gone = @($started | Where-Object { $_.Process.HasExited -and $_.Name -notin $stopped })
        if ($gone) { $problem = "$($gone[0].Name) quit before the end of the scenario"; break }
        if ((Get-Date) -gt $deadline) { $problem = "the scenario did not finish within $TimeoutMinutes minutes"; break }
    }
    if ($KeepOpen) { Read-Host 'Server and clients stay open - Enter closes them' | Out-Null }
} finally {
    # only the processes started above, clients first
    for ($i = $started.Count - 1; $i -ge 0; $i--) {
        $process = $started[$i].Process
        if ($process.HasExited) { continue }
        [void] $process.CloseMainWindow()
        if (-not $process.WaitForExit(15000)) { $process.Kill(); [void] $process.WaitForExit(10000) }
        Write-Host "$(Get-Date -Format HH:mm:ss) closed $($started[$i].Name) (pid $($process.Id))"
    }
    if (Test-Path -LiteralPath $missionPbo) { Remove-Item -LiteralPath $missionPbo -Force }
}

# ---------------------------------------------------------------- RPTs
$rpts = @()
foreach ($entry in $started) {
    $rpt = Get-Rpt $entry
    if (-not $rpt) { Write-Host "No RPT from $($entry.Name) in $($entry.Profiles)" -ForegroundColor Red; $problem = "$problem no RPT from $($entry.Name)".Trim(); continue }
    $copy = Join-Path $run "$($entry.Name).rpt"
    Copy-Item -LiteralPath $rpt.FullName -Destination $copy -Force
    $rpts += $copy
}
if (-not $rpts) { Write-Host "Verdict: FAILED - $problem" -ForegroundColor Red; exit 1 }

& (Join-Path $PSScriptRoot 'mptest-report.ps1') $run -Strict
$code = $LASTEXITCODE

# every script error, also from other mods (the report counts only those of the mission and this mod)
Write-Host ''
foreach ($rpt in $rpts) {
    $blocks = [regex]::Matches([IO.File]::ReadAllText($rpt), 'Error in expression <[\s\S]{0,2000}?File ([^\r\n]+?)\.\.\., line (\d+)')
    Write-Host "$(Split-Path $rpt -Leaf): $($blocks.Count) script errors"
    $blocks | ForEach-Object { "$($_.Groups[1].Value) line $($_.Groups[2].Value)" } | Group-Object | Sort-Object Count -Descending | ForEach-Object { Write-Host "    $($_.Count)x $($_.Name)" }
}

Write-Host "Run folder: $run"
if ($problem) { Write-Host "Verdict: FAILED - $problem" -ForegroundColor Red; exit 1 }
exit $code
