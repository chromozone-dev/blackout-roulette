# Shared paths for the tools scripts. Dot-source it: . "$PSScriptRoot/common.ps1"
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
$ModName = 'BlackoutRoulette'
$SteamAppId = '2835570'
$GodotVersion = '4.1.1'
$GodotExe = Join-Path $RepoRoot ".tools/godot/Godot_v$GodotVersion-stable_win64_console.exe"
$UserDataDir = Join-Path $env:APPDATA 'Godot/app_userdata/Buckshot Roulette'
$ModLog = Join-Path $UserDataDir 'blackout_roulette.log'

# Every Steam library folder on this machine.
function Get-SteamLibraries {
    $steamRoots = @()
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try {
            $p = (Get-ItemProperty $key -ErrorAction Stop).SteamPath
            if (-not $p) { $p = (Get-ItemProperty $key -ErrorAction Stop).InstallPath }
            if ($p) { $steamRoots += $p }
        } catch {}
    }
    $steamRoots += 'C:\Program Files (x86)\Steam'
    $libs = @()
    foreach ($root in ($steamRoots | Select-Object -Unique)) {
        $libs += $root
        $vdf = Join-Path $root 'steamapps/libraryfolders.vdf'
        if (Test-Path $vdf) {
            $libs += Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' |
                ForEach-Object { $_.Matches[0].Groups[1].Value -replace '\\\\', '\' }
        }
    }
    $libs | Select-Object -Unique
}

function Find-GameDir {
    if ($env:BUCKSHOT_GAME_DIR) { return $env:BUCKSHOT_GAME_DIR }
    $local = Join-Path $RepoRoot 'local.json'
    if (Test-Path $local) {
        $cfg = Get-Content $local -Raw | ConvertFrom-Json
        if ($cfg.gameDir) { return $cfg.gameDir }
    }
    foreach ($lib in Get-SteamLibraries) {
        $dir = Join-Path $lib 'steamapps/common/Buckshot Roulette/Buckshot Roulette_windows'
        if (Test-Path (Join-Path $dir 'Buckshot Roulette.exe')) { return (Resolve-Path $dir).Path }
    }
    throw 'Could not find Buckshot Roulette. Set BUCKSHOT_GAME_DIR or create local.json with {"gameDir": "..."}.'
}

function Stop-Game {
    Get-Process -Name 'Buckshot Roulette' -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}
