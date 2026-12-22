# Finding Buckshot Roulette. Dot-sourced by install.ps1 and uninstall.ps1 (in the release zip)
# and by the repo's tools/common.ps1.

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
    # Steam remembers libraries on drives that are gone; Join-Path throws on those.
    $libs | Select-Object -Unique | Where-Object { Test-Path $_ }
}

# The folder with "Buckshot Roulette.exe": BUCKSHOT_GAME_DIR, else the Steam libraries, else $null.
function Find-BuckshotDir {
    if ($env:BUCKSHOT_GAME_DIR) { return $env:BUCKSHOT_GAME_DIR }
    foreach ($lib in Get-SteamLibraries) {
        $dir = Join-Path $lib 'steamapps/common/Buckshot Roulette/Buckshot Roulette_windows'
        if (Test-Path (Join-Path $dir 'Buckshot Roulette.exe')) { return (Resolve-Path $dir).Path }
    }
    return $null
}

function Test-BuckshotDir([string]$Dir) {
    return $Dir -and (Test-Path (Join-Path $Dir 'Buckshot Roulette.exe'))
}

function Stop-Game {
    Get-Process -Name 'Buckshot Roulette' -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}
