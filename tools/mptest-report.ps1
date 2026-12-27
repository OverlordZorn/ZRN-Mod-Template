<#
.SYNOPSIS
    Evaluates the RPTs of an MP test round (mission .hemtt\missions\mptest.<world>): merges the tagged lines
    of the server and every client, prints a summary per test and writes a markdown report.

.DESCRIPTION
    Every line the mission logs looks like this (fn_log.sqf):
      [<tag>] <UTC time> | <session> | <machine> | <test id> | <PASS|FAIL|INFO|MARK> | <details>
    The script
      - reads one or more RPT files or folders (default: the newest RPT in %LOCALAPPDATA%\Arma 3),
      - keeps the lines of one session (default: the newest; -Session <id> or -AllSessions),
      - merges them by UTC time, drops the server's copies of client marks (same machine, test and number),
      - per test: the latest result of each automatic check per machine, the latest mark of each player,
        checks that failed first and passed later (named in the verdict; with -Strict every FAIL line counts),
        conflicts (players disagree, a mark against the automatic result, different mod versions),
      - counts script errors in the RPTs that come from the mission or the mod (prefix in .hemtt\project.toml),
      - writes mptest-report-<session>.md next to the first RPT.
    Exit code 0 when no test failed, nothing conflicts and there are no such script errors; 1 otherwise
    (also when no tagged line was found).

.EXAMPLE
    .\tools\mptest-report.ps1
    .\tools\mptest-report.ps1 C:\rpts\server.rpt, C:\rpts\client1.rpt, C:\rpts\client2.rpt
    .\tools\mptest-report.ps1 C:\rpts -Timeline
    .\tools\mptest-report.ps1 -Mission test.VR        # the tasks of the singleplayer test mission
    .\tools\mptest-report.ps1 C:\rpts -Session S20261212T140100
#>
param(
    # RPT files or folders (all *.rpt inside). Default: the newest RPT in %LOCALAPPDATA%\Arma 3.
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]] $Path = @(),
    # Only this session (the id in the log lines). Default: the newest session found.
    [string] $Session = '',
    # All sessions together instead of the newest.
    [switch] $AllSessions,
    # Also print every merged line, not only the summary.
    [switch] $Timeline,
    # Every FAIL line of an automatic check counts, also when a check with the same name passed later. For rounds
    # without players (mptest-local.ps1): nobody repeats a step there, so a later PASS doesn't take the FAIL back.
    [switch] $Strict,
    # The mission in .hemtt\missions with the tag and the test titles. Default: mptest.<world>.
    [string] $Mission = 'mptest.*',
    # Where to write the markdown report. Default: next to the first RPT.
    [string] $Report = ''
)

$ErrorActionPreference = 'Stop'
# the tag and the test titles come from the mission
$missionDir = @(Get-ChildItem -Path (Join-Path $PSScriptRoot '..\.hemtt\missions') -Directory -Filter $Mission -ErrorAction SilentlyContinue)[0].FullName
if (-not $missionDir) { Write-Host "No mission .hemtt\missions\$Mission" -ForegroundColor Red; exit 1 }
if ([IO.File]::ReadAllText((Join-Path $missionDir 'description.ext')) -notmatch '(?m)^\s*mptest_logTag\s*=\s*"([^"]+)"') {
    Write-Host 'No mptest_logTag in description.ext' -ForegroundColor Red; exit 1
}
$tag = "[$($Matches[1])]"
$linePattern = [regex]::Escape($tag) + ' (\S+) \| (\S+) \| (\S+) \| (\S+) \| (PASS|FAIL|INFO|MARK) \| ?(.*)$'

# ---------------------------------------------------------------- the RPT files
$files = @()
if ($Path.Count -eq 0) {
    $dir = Join-Path $env:LOCALAPPDATA 'Arma 3'
    $newest = Get-ChildItem -Path $dir -Filter '*.rpt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($null -eq $newest) { Write-Host "No RPT found in $dir" -ForegroundColor Red; exit 1 }
    $files += $newest.FullName
} else {
    foreach ($p in $Path) {
        foreach ($part in ($p -split ',')) {
            $part = $part.Trim()
            if ($part -eq '') { continue }
            if (Test-Path -LiteralPath $part -PathType Container) {
                $files += Get-ChildItem -LiteralPath $part -Filter '*.rpt' | Sort-Object LastWriteTime | ForEach-Object { $_.FullName }
            } elseif (Test-Path -LiteralPath $part) {
                $files += (Resolve-Path -LiteralPath $part).Path
            } else {
                Write-Host "Not found: $part" -ForegroundColor Red
                exit 1
            }
        }
    }
}
if ($files.Count -eq 0) { Write-Host 'No RPT files given.' -ForegroundColor Red; exit 1 }

# ---------------------------------------------------------------- test titles from the mission (stringtable.xml)
$titles = [ordered]@{}
$questions = @{}    # tests that ask the player something
$testsFile = Join-Path $missionDir 'stringtable.xml'
if (Test-Path -LiteralPath $testsFile) {
    $strings = New-Object Xml.XmlDocument
    $strings.Load((Resolve-Path -LiteralPath $testsFile).Path)
    foreach ($key in $strings.SelectNodes('//Key')) {
        if ($key.ID -match '^STR_mptest_([A-Z]\d\d)_title$') { $titles[$Matches[1]] = $key.English }
        if ($key.ID -match '^STR_mptest_([A-Z]\d\d)_question$') { $questions[$Matches[1]] = $true }
    }
}

# script errors that count: from the mod (its prefix in project.toml), or from the mission - in multiplayer its folder
# is __cur_mp, so also by the names of its scripts
$missionScripts = @('mptest')
$project = Join-Path $PSScriptRoot '..\.hemtt\project.toml'
if ((Test-Path -LiteralPath $project) -and [IO.File]::ReadAllText($project) -match '(?m)^\s*prefix\s*=\s*"([^"]+)"') { $missionScripts += [regex]::Escape($Matches[1]) }
if (Test-Path -LiteralPath $missionDir) {
    $missionScripts += Get-ChildItem -LiteralPath $missionDir -Recurse -Filter '*.sqf' | ForEach-Object { [regex]::Escape($_.Name) }
}
$errorSources = '(' + ($missionScripts -join '|') + ')'

# ---------------------------------------------------------------- read the lines
$records = New-Object System.Collections.Generic.List[object]
$scriptErrors = New-Object System.Collections.Generic.List[object]
$culture = [Globalization.CultureInfo]::InvariantCulture
$styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal

foreach ($file in $files) {
    $lines = [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8)
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]

        if ($line.Contains('Error in expression')) {
            # the "File ..." line of the error block names the script
            $source = ''
            for ($j = $i + 1; $j -lt [Math]::Min($i + 12, $lines.Length); $j++) {
                if ($lines[$j] -match 'File (.+?)(\.\.\., line|, line)\s*(\d+)') { $source = "$($Matches[1]) line $($Matches[3])"; break }
            }
            if ($source -match $errorSources) {
                $scriptErrors.Add([pscustomobject]@{ Rpt = (Split-Path $file -Leaf); Line = $i + 1; Source = $source })
            }
            continue
        }

        if (-not $line.Contains($tag)) { continue }
        $m = [regex]::Match($line, $linePattern)
        if (-not $m.Success) { continue }
        $time = [datetime]::MinValue
        [void][datetime]::TryParseExact($m.Groups[1].Value, 'yyyy-MM-ddTHH:mm:ss.fffZ', $culture, $styles, [ref]$time)
        $details = $m.Groups[6].Value.Trim()
        $check = ($details -split ' \| ', 2)[0]
        $records.Add([pscustomobject]@{
            Time    = $time
            Session = $m.Groups[2].Value
            Machine = $m.Groups[3].Value
            Test    = $m.Groups[4].Value
            Status  = $m.Groups[5].Value
            Details = $details
            Check   = $check
            Rpt     = (Split-Path $file -Leaf)
        })
    }
}

if ($records.Count -eq 0) {
    Write-Host "No $tag lines in: $($files -join ', ')" -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------- one session
$sessions = @($records | Group-Object Session | ForEach-Object {
    [pscustomobject]@{ Session = $_.Name; Count = $_.Count; Last = ($_.Group | Measure-Object Time -Maximum).Maximum }
} | Sort-Object Last)
if (-not $AllSessions) {
    if ($Session -eq '') { $Session = $sessions[-1].Session }
    $records = @($records | Where-Object { $_.Session -eq $Session -or $_.Session -eq '-' })
    if ($records.Count -eq 0) { Write-Host "No lines of session $Session" -ForegroundColor Red; exit 1 }
}
$sessionText = if ($AllSessions) { 'all sessions' } else { $Session }

# marks: the server logs a copy of every client mark - keep one per machine, test and number
$seen = @{}
$merged = New-Object System.Collections.Generic.List[object]
foreach ($r in ($records | Sort-Object Time, Machine)) {
    $key = $null
    if ($r.Status -eq 'MARK') {
        $number = ''
        if ($r.Details -match '\| #(\d+)') { $number = $Matches[1] }
        $key = "MARK|$($r.Session)|$($r.Machine)|$($r.Test)|$number"
    } else {
        $key = "LINE|$($r.Rpt)|$($r.Time.Ticks)|$($r.Machine)|$($r.Test)|$($r.Details)"
    }
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    $merged.Add($r)
}

$machines = @($merged | Select-Object -ExpandProperty Machine -Unique | Sort-Object)

# ---------------------------------------------------------------- per test
$order = @($titles.Keys) + @($merged | Select-Object -ExpandProperty Test -Unique | Sort-Object | Where-Object { -not $titles.Contains($_) })
$results = New-Object System.Collections.Generic.List[object]
$anyFail = $false

foreach ($test in $order) {
    $lines = @($merged | Where-Object { $_.Test -eq $test })
    $auto = @($lines | Where-Object { $_.Status -eq 'PASS' -or $_.Status -eq 'FAIL' })
    $marks = @($lines | Where-Object { $_.Status -eq 'MARK' })
    $infos = @($lines | Where-Object { $_.Status -eq 'INFO' })

    # latest result of each check on each machine
    $latest = New-Object System.Collections.Generic.List[object]
    $autoFails = New-Object System.Collections.Generic.List[object]
    $autoPass = New-Object System.Collections.Generic.List[object]
    # the FAIL lines of checks that passed later: they don't fail the test, but nobody may miss them
    $earlierFails = New-Object System.Collections.Generic.List[object]
    foreach ($group in ($auto | Group-Object Machine, Check)) {
        $last = $group.Group | Sort-Object Time | Select-Object -Last 1
        $fails = @($group.Group | Where-Object { $_.Status -eq 'FAIL' })
        $latest.Add($last)
        if ($Strict -and $fails.Count -gt 0) { foreach ($f in $fails) { $autoFails.Add($f) } }
        elseif ($last.Status -eq 'FAIL') { $autoFails.Add($last) }
        else {
            $autoPass.Add($last)
            foreach ($f in $fails) { $earlierFails.Add($f) }
        }
    }
    # "steps": the player did what the task says. That says nothing about the result when the task asks a question
    $autoProof = @($autoPass | Where-Object { $_.Check -ne 'steps' -or -not $questions[$test] })

    # latest mark of each player
    $lastMarks = @($marks | Group-Object Machine | ForEach-Object { $_.Group | Sort-Object Time | Select-Object -Last 1 })
    $markResults = @($lastMarks | ForEach-Object { ($_.Details -split ' \| ')[0].Trim() })

    $conflicts = New-Object System.Collections.Generic.List[string]
    if (($markResults -contains 'PASS') -and ($markResults -contains 'FAIL')) { $conflicts.Add('players disagree (PASS and FAIL)') }
    if ($autoFails.Count -gt 0 -and ($markResults -contains 'PASS')) { $conflicts.Add('marked PASS, but an automatic check failed') }
    if ($autoFails.Count -eq 0 -and $autoProof.Count -gt 0 -and ($markResults -contains 'FAIL')) { $conflicts.Add('marked FAIL, but every automatic check passed') }
    $versions = @($latest | Where-Object { $_.Check -eq 'versions' } | Select-Object -ExpandProperty Details -Unique)
    if ($versions.Count -gt 1) { $conflicts.Add("different mod versions on the machines ($($versions.Count) variants)") }

    $verdict = 'OPEN'
    if ($autoFails.Count -gt 0 -or ($markResults -contains 'FAIL') -or $conflicts.Count -gt 0) {
        $verdict = 'FAIL'
    } elseif ($markResults -contains 'PASS') {
        $verdict = 'PASS'
    } elseif ($markResults.Count -gt 0) {
        $verdict = 'SKIP'
    } elseif ($autoProof.Count -gt 0) {
        $verdict = 'PASS (auto)'
    } elseif ($infos.Count -gt 0 -and -not $questions[$test]) {
        $verdict = 'INFO only'
    }
    if ($verdict -eq 'FAIL') { $anyFail = $true }

    $title = ''
    if ($titles.Contains($test)) { $title = $titles[$test] }
    $results.Add([pscustomobject]@{
        Test         = $test
        Title        = $title
        Verdict      = $verdict
        AutoPass     = $autoPass.Count
        AutoFail     = $autoFails.Count
        EarlierFails = $earlierFails
        Info         = $infos.Count
        Marks        = (($lastMarks | ForEach-Object { "$($_.Machine)=$((($_.Details -split ' \| ')[0]).Trim())" }) -join ', ')
        MarkLines    = $lastMarks
        FailLines    = $autoFails
        Conflicts    = $conflicts
    })
}

# ---------------------------------------------------------------- console
$colors = @{ 'PASS' = 'Green'; 'PASS (auto)' = 'Green'; 'FAIL' = 'Red'; 'SKIP' = 'DarkGray'; 'OPEN' = 'Yellow'; 'INFO only' = 'Gray' }
Write-Host ''
Write-Host "MP test report - $sessionText" -ForegroundColor Cyan
Write-Host "RPTs: $($files.Count), lines: $($merged.Count), machines: $($machines -join ', ')"
if ($sessions.Count -gt 1) { Write-Host "Sessions in these RPTs: $(($sessions | ForEach-Object { "$($_.Session) ($($_.Count))" }) -join ', ')" -ForegroundColor DarkGray }
Write-Host ''

if ($Timeline) {
    foreach ($r in $merged) {
        $c = 'Gray'
        if ($r.Status -eq 'FAIL') { $c = 'Red' } elseif ($r.Status -eq 'PASS') { $c = 'Green' } elseif ($r.Status -eq 'MARK') { $c = 'Cyan' }
        Write-Host ("{0:HH:mm:ss.fff}  {1,-28} {2,-4} {3,-4} {4}" -f $r.Time, $r.Machine, $r.Test, $r.Status, $r.Details) -ForegroundColor $c
    }
    Write-Host ''
}

foreach ($r in $results) {
    $head = "{0,-4} {1,-12} auto {2,2} pass / {3,2} fail   {4}" -f $r.Test, $r.Verdict, $r.AutoPass, $r.AutoFail, $r.Title
    Write-Host $head -ForegroundColor $colors[$r.Verdict]
    if ($r.Marks -ne '') { Write-Host "       marks: $($r.Marks)" }
    foreach ($m in $r.MarkLines) {
        $note = (($m.Details -split ' \| ', 3) | Select-Object -Index 2)
        if ($note) { Write-Host "       note $($m.Machine): $note" -ForegroundColor DarkCyan }
    }
    foreach ($f in $r.FailLines) { Write-Host "       FAIL $($f.Machine): $($f.Details)" -ForegroundColor Red }
    foreach ($f in $r.EarlierFails) { Write-Host "       FAIL first, PASS later $($f.Machine): $($f.Details)" -ForegroundColor Yellow }
    foreach ($c in $r.Conflicts) { Write-Host "       CONFLICT: $c" -ForegroundColor Magenta }
}

if ($scriptErrors.Count -gt 0) {
    Write-Host ''
    Write-Host "Script errors from the mission or the mod: $($scriptErrors.Count)" -ForegroundColor Red
    foreach ($e in ($scriptErrors | Select-Object -First 20)) { Write-Host "       $($e.Rpt):$($e.Line) $($e.Source)" -ForegroundColor Red }
}

# ---------------------------------------------------------------- markdown report
if ($Report -eq '') {
    $name = 'mptest-report-{0}.md' -f ($sessionText -replace '[^A-Za-z0-9_-]', '_')
    $Report = Join-Path (Split-Path $files[0] -Parent) $name
}
$md = New-Object System.Text.StringBuilder
function Add-Md([string] $text) { [void]$md.AppendLine($text) }
function Format-Cell([string] $text) { ($text -replace '\|', '\|') -replace '[\r\n]+', ' ' }

Add-Md "# MP test report - $sessionText"
Add-Md ''
Add-Md "Created: $((Get-Date).ToString('yyyy-MM-dd HH:mm'))  "
Add-Md "RPTs: $(($files | ForEach-Object { Split-Path $_ -Leaf }) -join ', ')  "
Add-Md "Machines: $($machines -join ', ')"
Add-Md ''
Add-Md '| Test | Title | Result | Auto PASS | Auto FAIL | Answers | Conflicts |'
Add-Md '|---|---|---|---|---|---|---|'
foreach ($r in $results) {
    Add-Md ("| {0} | {1} | {2} | {3} | {4} | {5} | {6} |" -f $r.Test, (Format-Cell $r.Title), $r.Verdict, $r.AutoPass, $r.AutoFail, (Format-Cell $r.Marks), (Format-Cell ($r.Conflicts -join '; ')))
}
Add-Md ''
Add-Md '## Failures, conflicts and notes'
Add-Md ''
foreach ($r in $results) {
    $notes = @($r.MarkLines | Where-Object { (($_.Details -split ' \| ', 3) | Select-Object -Index 2) })
    if ($r.FailLines.Count -eq 0 -and $r.EarlierFails.Count -eq 0 -and $r.Conflicts.Count -eq 0 -and $notes.Count -eq 0) { continue }
    Add-Md "### $($r.Test) $($r.Title)"
    foreach ($f in $r.FailLines) { Add-Md "- FAIL ``$($f.Machine)``: $(Format-Cell $f.Details)" }
    foreach ($f in $r.EarlierFails) { Add-Md "- FAIL first, PASS later ``$($f.Machine)``: $(Format-Cell $f.Details)" }
    foreach ($c in $r.Conflicts) { Add-Md "- CONFLICT: $c" }
    foreach ($n in $notes) { Add-Md "- Note ``$($n.Machine)`` ($((($n.Details -split ' \| ')[0]).Trim())): $(Format-Cell (($n.Details -split ' \| ', 3) | Select-Object -Index 2))" }
    Add-Md ''
}
if ($scriptErrors.Count -gt 0) {
    Add-Md '## Script errors (mission and mod)'
    Add-Md ''
    foreach ($e in $scriptErrors) { Add-Md "- $($e.Rpt):$($e.Line) $(Format-Cell $e.Source)" }
    Add-Md ''
}
Add-Md '## Timeline (UTC, all machines)'
Add-Md ''
Add-Md '| Time | Machine | Test | Status | Details |'
Add-Md '|---|---|---|---|---|'
foreach ($r in $merged) {
    Add-Md ("| {0:HH:mm:ss.fff} | {1} | {2} | {3} | {4} |" -f $r.Time, (Format-Cell $r.Machine), $r.Test, $r.Status, (Format-Cell $r.Details))
}
[IO.File]::WriteAllText($Report, $md.ToString(), (New-Object Text.UTF8Encoding $false))

# ---------------------------------------------------------------- verdict
$failed = @($results | Where-Object { $_.Verdict -eq 'FAIL' })
$open = @($results | Where-Object { $_.Verdict -eq 'OPEN' })
Write-Host ''
Write-Host "Report: $Report"
if ($anyFail -or $scriptErrors.Count -gt 0) {
    Write-Host ("Verdict: FAILED - {0} tests failed, {1} script errors, {2} open" -f $failed.Count, $scriptErrors.Count, $open.Count) -ForegroundColor Red
    exit 1
}
$repeated = @($results | Where-Object { $_.EarlierFails.Count -gt 0 } | ForEach-Object { $_.Test })
if ($repeated) {
    # two different checks with one name look the same as a repeated one: a person has to look
    Write-Host ("Verdict: PASSED, but look at {0}: checks failed first and passed later - {1} open (not marked, no automatic result)" -f ($repeated -join ', '), $open.Count) -ForegroundColor Yellow
    exit 0
}
Write-Host ("Verdict: PASSED - no failed test, {0} open (not marked, no automatic result)" -f $open.Count) -ForegroundColor Green
exit 0
