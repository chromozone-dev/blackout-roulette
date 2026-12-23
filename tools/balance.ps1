# Simulates thousands of rounds through the mod's referee: how many sips each player ends up
# with, and which rules they come from. No game needed.
#
#   ./tools/balance.ps1 -Preset casual
#   ./tools/balance.ps1 -Mode russian_roulette
#   ./tools/balance.ps1 -Mode liars_dice
[CmdletBinding()]
param(
    [ValidateSet('casual', 'standard', 'degenerate', 'sober')][string]$Preset = 'standard',
    [ValidateSet('buckshot', 'russian_roulette', 'liars_dice')][string]$Mode = 'buckshot',
    [switch]$DoubleBarrel,           # Buckshot Roulette with that mutation on
    [int]$Charges = 0,               # 0: the usual ones
    [int]$Rounds = 800,
    [int]$Seed = 1
)
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$table = $Mode
if ($DoubleBarrel) { $table += '+double_barrel' }
$simArgs = @("--table=$table", "--preset=$Preset", "--rounds=$Rounds", "--seed=$Seed")
if ($Charges -gt 0) { $simArgs += "--charges=$Charges" }
& $GodotExe --headless --path $RepoRoot --script res://tools/balance_sim.gd -- $simArgs
exit $LASTEXITCODE
