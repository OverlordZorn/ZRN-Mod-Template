<#
.SYNOPSIS
    Packs the MP test mission (.hemtt\missions\mptest.<world>) into a PBO for a dedicated server.

.DESCRIPTION
    HEMTT 1.24 packs only addons: `hemtt utils pbo` can inspect, extract and unpack, but not pack, and the missions
    under .hemtt\missions are only linked into the game for `hemtt launch`. So this script writes the PBO itself -
    the plain, uncompressed format the game reads (header entries, file data, SHA1 checksum). The mission stays
    text (mission.sqm is not binarized). The result is checked with `hemtt utils pbo inspect` when hemtt is found.

    The mission is no part of the mod: copy the PBO into the server's MPMissions folder and start it there.

.EXAMPLE
    .\tools\mptest-pack.ps1
    .\tools\mptest-pack.ps1 -Destination D:\A3Server\MPMissions
#>
param(
    # Folder for the PBO. Default: .hemttout in the repository.
    [string] $Destination = '',
    # Adds a scenario.txt: the mission then runs the unattended two-player scenario (tools\mptest-local.ps1).
    [switch] $Scenario,
    # With -Scenario: words written into scenario.txt, one per line. The mission reads them (mptest_options).
    [string[]] $Options = @()
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$found = @(Get-ChildItem -Path (Join-Path $root '.hemtt\missions') -Directory -Filter 'mptest.*')
if ($found.Count -ne 1) { throw "Expected one mission .hemtt\missions\mptest.<world>, found $($found.Count)" }
$mission = $found[0].FullName
if (-not (Test-Path -LiteralPath (Join-Path $mission 'mission.sqm'))) { throw "No mission.sqm in $mission" }
if ($Destination -eq '') { $Destination = Join-Path $root '.hemttout' }
New-Item -ItemType Directory -Force -Path $Destination | Out-Null
$pbo = Join-Path $Destination "$($found[0].Name).pbo"

# test.VR has the same framework: a mission can't use files of another one
$other = Join-Path $root '.hemtt\missions\test.VR\framework'
if (Test-Path -LiteralPath $other) {
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $mission 'framework') -Filter '*.sqf') {
        $twin = Join-Path $other $file.Name
        if (-not (Test-Path -LiteralPath $twin) -or (Get-FileHash $twin).Hash -ne (Get-FileHash $file.FullName).Hash) {
            Write-Warning "framework\$($file.Name) differs from the one in test.VR"
        }
    }
}

# every file of the mission, without the smoke test switch and 3DEN's temporary copies
$files = @(Get-ChildItem -LiteralPath $mission -Recurse -File | Where-Object {
    $_.Name -ne 'smoke.txt' -and $_.Name -ne 'suites.txt' -and $_.Name -ne 'scenario.txt' -and -not $_.Name.StartsWith('~')
} | Sort-Object FullName)

$stream = New-Object System.IO.MemoryStream
$writer = New-Object System.IO.BinaryWriter($stream)
$ascii = [Text.Encoding]::ASCII

function Write-Entry($name, [uint32] $method, [uint32] $size, [uint32] $time, [uint32] $dataSize) {
    $writer.Write($ascii.GetBytes($name))
    $writer.Write([byte] 0)
    $writer.Write($method)
    $writer.Write($size)
    $writer.Write([uint32] 0)
    $writer.Write($time)
    $writer.Write($dataSize)
}

# header: the version entry ("Vers") with an empty property list, one entry per file, an empty entry at the end
Write-Entry '' 0x56657273 0 0 0
$writer.Write([byte] 0)

$epoch = New-Object DateTime(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
$entries = @(foreach ($file in $files) {
    $relative = $file.FullName.Substring($mission.Length).TrimStart('\', '/') -replace '/', '\'
    if ($relative -match '[^\x20-\x7E]') { throw "Non-ASCII file name in the mission: $relative" }
    [pscustomobject]@{ Name = $relative; Time = $file.LastWriteTimeUtc; Bytes = [IO.File]::ReadAllBytes($file.FullName) }
})
if ($Scenario) {
    $text = "written by tools\mptest-pack.ps1 -Scenario`r`n"
    foreach ($option in $Options) { $text += "$option`r`n" }
    $entries += [pscustomobject]@{ Name = 'scenario.txt'; Time = [DateTime]::UtcNow; Bytes = $ascii.GetBytes($text) }
}
# sorted by name: hemtt calculates the checksum over the sorted files
$entries = @($entries | Sort-Object Name)
$data = @()
foreach ($entry in $entries) {
    Write-Entry $entry.Name 0 $entry.Bytes.Length ([uint32] [Math]::Floor(($entry.Time - $epoch).TotalSeconds)) $entry.Bytes.Length
    $data += , $entry.Bytes
}
Write-Entry '' 0 0 0 0

foreach ($bytes in $data) { $writer.Write($bytes) }
$writer.Flush()

# checksum: a zero byte and the SHA1 of everything before it
$content = $stream.ToArray()
$sha1 = [Security.Cryptography.SHA1]::Create().ComputeHash($content)
$out = New-Object System.IO.MemoryStream
$out.Write($content, 0, $content.Length)
$out.WriteByte(0)
$out.Write($sha1, 0, $sha1.Length)
[IO.File]::WriteAllBytes($pbo, $out.ToArray())

Write-Host "Packed $($entries.Count) files into $pbo ($([Math]::Round((Get-Item $pbo).Length / 1KB, 1)) KB)" -ForegroundColor Green

$hemtt = Get-Command hemtt -ErrorAction SilentlyContinue
if ($hemtt) {
    & $hemtt.Source utils pbo inspect $pbo
    if ($LASTEXITCODE -ne 0) { Write-Host 'hemtt could not read the PBO' -ForegroundColor Red; exit 1 }
}
