# Shared paths for the tools scripts. Dot-source it: . "$PSScriptRoot/common.ps1"
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
$ModName = 'BlackoutRoulette'
$SteamAppId = '2835570'
$GodotVersion = '4.1.1'
$GodotExe = Join-Path $RepoRoot ".tools/godot/Godot_v$GodotVersion-stable_win64_console.exe"
$UserDataDir = Join-Path $env:APPDATA 'Godot/app_userdata/Buckshot Roulette'
$ModLog = Join-Path $UserDataDir 'blackout_roulette.log'

. (Join-Path $RepoRoot 'packaging/game.ps1') # Get-SteamLibraries, Find-BuckshotDir, Stop-Game

# The game folder: local.json's gameDir, else BUCKSHOT_GAME_DIR or the Steam libraries.
function Find-GameDir {
    $local = Join-Path $RepoRoot 'local.json'
    if (Test-Path $local) {
        $cfg = Get-Content $local -Raw | ConvertFrom-Json
        if ($cfg.gameDir) { return $cfg.gameDir }
    }
    $dir = Find-BuckshotDir
    if ($dir) { return $dir }
    throw 'Could not find Buckshot Roulette. Set BUCKSHOT_GAME_DIR or create local.json with {"gameDir": "..."}.'
}

