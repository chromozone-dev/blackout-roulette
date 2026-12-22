# Simulates thousands of rounds through the mod's referee: how many sips each player ends up
# with, and which rules they come from. No game needed.
[CmdletBinding()]
param(
    [ValidateSet('casual', 'standard', 'degenerate', 'sober')][string]$Preset = 'standard',
    [int]$Charges = 3,
    [int]$Rounds = 800,
    [int]$Seed = 1
)
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
& $GodotExe --headless --path $RepoRoot --script res://tools/balance_sim.gd -- "--preset=$Preset" "--charges=$Charges" "--rounds=$Rounds" "--seed=$Seed"
exit $LASTEXITCODE
