# Installs the mod into the game folder:
#   <game>/mods/BlackoutRoulette/   a copy of mod/
#   <game>/override.cfg             tells Godot to load mods/BlackoutRoulette/blackout_roulette.gd
# Every player needs this for the calls to show. Run tools/uninstall.ps1 to remove it.
[CmdletBinding()]
param([string]$GameDir)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
$target = Join-Path $GameDir "mods/$ModName"
$override = Join-Path $GameDir 'override.cfg'
$marker = '; Blackout Roulette'

Stop-Game

if ((Test-Path $override) -and -not (Select-String -Path $override -SimpleMatch $marker -Quiet)) {
    $backup = "$override.before-blackout"
    Copy-Item $override $backup -Force
    Write-Warning "Found an override.cfg that isn't ours; saved a copy to $backup. Merge it by hand if another mod needs it."
}

if (Test-Path $target) { Remove-Item $target -Recurse -Force }
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item (Join-Path $RepoRoot 'mod/*') $target -Recurse -Force

# Godot wants forward slashes. The path is absolute because override.cfg can't point at a file
# relative to the game folder.
$script = (Join-Path $target 'blackout_roulette.gd') -replace '\\', '/'
@"
$marker mod loader. Delete this file (or run tools/uninstall.ps1) to turn the mod off.
[autoload]

BlackoutRoulette="*$script"
"@ | Set-Content -Path $override -Encoding utf8NoBOM

Write-Host "Installed Blackout Roulette to $target"
