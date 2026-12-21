# Removes Blackout Roulette from Buckshot Roulette and puts back any override.cfg it replaced.
# Your rules (blackout_roulette.json in the game's app data) are kept.
[CmdletBinding()]
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/game.ps1"

if (-not $GameDir) { $GameDir = Find-BuckshotDir }
while (-not (Test-BuckshotDir $GameDir)) {
    if (-not [Environment]::UserInteractive) { throw 'Could not find Buckshot Roulette. Pass -GameDir or set BUCKSHOT_GAME_DIR.' }
    $GameDir = (Read-Host 'Could not find Buckshot Roulette. Paste the folder that has "Buckshot Roulette.exe"').Trim('"', ' ')
}
$target = Join-Path $GameDir 'mods/BlackoutRoulette'
$override = Join-Path $GameDir 'override.cfg'

Stop-Game
if (Test-Path $target) { Remove-Item $target -Recurse -Force }
$mods = Join-Path $GameDir 'mods'
if ((Test-Path $mods) -and -not (Get-ChildItem $mods)) { Remove-Item $mods }
if ((Test-Path $override) -and (Select-String -Path $override -SimpleMatch '; Blackout Roulette' -Quiet)) {
    Remove-Item $override
}
if (Test-Path "$override.before-blackout") { Move-Item "$override.before-blackout" $override -Force }
Write-Host 'Blackout Roulette removed.'
