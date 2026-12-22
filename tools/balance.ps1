# Simulates thousands of rounds through the mod's referee: how many sips each player ends up
# with, and which rules they come from. No game needed.
[CmdletBinding()]
param(
    [ValidateSet('casual', 'standard', 'degenerate', 'sober')][string]$Preset = 'standard',
    [switch]$DoubleBarrel,           # with that mutation on, at its recommended settings
    [int]$Charges = 0,               # 0: 3, or what the mutation recommends
    [int]$Rounds = 800,
    [int]$Seed = 1
)
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$simArgs = @("--preset=$Preset", "--rounds=$Rounds", "--seed=$Seed")
if ($Charges -gt 0) { $simArgs += "--charges=$Charges" }
if ($DoubleBarrel) { $simArgs += '--double' }
& $GodotExe --headless --path $RepoRoot --script res://tools/balance_sim.gd -- $simArgs
exit $LASTEXITCODE
