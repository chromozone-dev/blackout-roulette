# Screenshots of the Double Barrel shotgun in the real game: on the table, in hand, breaking open,
# under the magnifying glass, sawn off. Runs short bot matches side by side in sandboxes (about a
# minute) and gathers the pictures in .tools/gun-shots.
[CmdletBinding()]
param([int[]]$Seeds = @(1, 2), [double]$Speed = 1.5, [int]$Seconds = 55)
. "$PSScriptRoot/common.ps1"

$out = Join-Path $RepoRoot '.tools/gun-shots'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory $out | Out-Null
$jobs = foreach ($s in $Seeds) {
    $shots = Join-Path $RepoRoot ".tools/sandbox/gun$s/appdata/Godot/app_userdata/Buckshot Roulette/screenshots"
    if (Test-Path $shots) { Remove-Item (Join-Path $shots '*.png') }
    Start-Job -ScriptBlock {
        param($launch, $s, $speed, $seconds)
        & $launch -Sandbox "gun$s" -Bots -Autoplay -Rounds 1 -Quit -Wait -Speed $speed -Seed $s -Screenshots 1 `
            -Flags gun, record, 'mutations=double_barrel', 'charges=6' -TimeoutSeconds $seconds
    } -ArgumentList (Join-Path $PSScriptRoot 'launch.ps1'), $s, $Speed, $Seconds
}
$jobs | Wait-Job -Timeout ($Seconds + 30) | Out-Null
foreach ($i in 0..($Seeds.Count - 1)) {
    $s = $Seeds[$i]
    Receive-Job $jobs[$i] 6>&1 3>&1 2>&1 | ForEach-Object { "$_" } | Select-String 'FAIL|ERROR|mutations:|Parse' | ForEach-Object { "seed ${s}: $_" }
    $shots = Join-Path $RepoRoot ".tools/sandbox/gun$s/appdata/Godot/app_userdata/Buckshot Roulette/screenshots"
    Get-ChildItem $shots -Filter *.png -ErrorAction SilentlyContinue | Copy-Item -Destination { Join-Path $out "s${s}_$($_.Name)" }
}
$jobs | Remove-Job -Force
Get-ChildItem $out | ForEach-Object Name
