# Removes the mod from the game folder and puts back any override.cfg it replaced.
[CmdletBinding()]
param([string]$GameDir)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
$target = Join-Path $GameDir "mods/$ModName"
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
