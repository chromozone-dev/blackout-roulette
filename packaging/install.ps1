# Installs Blackout Roulette into Buckshot Roulette:
#   <game>/mods/BlackoutRoulette/   the mod
#   <game>/override.cfg             tells the game to load it (an absolute path, so it's written here)
# Run Install.cmd (release zip) or tools/install.ps1 (repo). Uninstall.cmd undoes it.
[CmdletBinding()]
param(
    [string]$Source, # default: the BlackoutRoulette folder next to this script
    [string]$GameDir,
    [switch]$KeepGameRunning # tools/launch.ps1 -Sandbox: this isn't the copy being played
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/game.ps1"

# Not a param default: Windows PowerShell 5.1 (what Install.cmd runs) has no $PSScriptRoot there.
if (-not $Source) { $Source = Join-Path $PSScriptRoot 'BlackoutRoulette' }

if (-not (Test-Path (Join-Path $Source 'blackout_roulette.gd'))) { throw "No mod at $Source" }
if (-not $GameDir) { $GameDir = Find-BuckshotDir }
while (-not (Test-BuckshotDir $GameDir)) {
    if (-not [Environment]::UserInteractive) { throw 'Could not find Buckshot Roulette. Pass -GameDir or set BUCKSHOT_GAME_DIR.' }
    $GameDir = (Read-Host 'Could not find Buckshot Roulette. Paste the folder that has "Buckshot Roulette.exe"').Trim('"', ' ')
}

$target = Join-Path $GameDir 'mods/BlackoutRoulette'
$override = Join-Path $GameDir 'override.cfg'
$marker = '; Blackout Roulette'

if (-not $KeepGameRunning) { Stop-Game }

if ((Test-Path $override) -and -not (Select-String -Path $override -SimpleMatch $marker -Quiet)) {
    $backup = "$override.before-blackout"
    Copy-Item $override $backup -Force
    Write-Warning "Found an override.cfg that isn't ours; saved a copy to $backup. Merge it by hand if another mod needs it."
}

if (Test-Path $target) { Remove-Item $target -Recurse -Force }
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item (Join-Path $Source '*') $target -Recurse -Force

# Godot wants forward slashes, and an absolute path: override.cfg can't point at a file
# relative to the game folder.
$script = (Join-Path $target 'blackout_roulette.gd') -replace '\\', '/'
$text = @"
$marker mod loader. Delete this file (or run Uninstall.cmd) to turn the mod off.
[autoload]

BlackoutRoulette="*$script"
"@
[IO.File]::WriteAllText($override, $text + "`n", (New-Object Text.UTF8Encoding $false))

Write-Host "Installed Blackout Roulette to $target"
