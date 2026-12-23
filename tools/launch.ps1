# Starts the game with the mod. Steam must be running.
#
#   ./tools/launch.ps1 -Install                     reinstall from mod/, then launch normally
#   ./tools/launch.ps1 -Play                         play a match against 3 bots, with every mutation on
#                                                    (or pick: -Flags "mutations=double_barrel")
#                                                    Bot matches skip the game's intro; -Flags intro plays it
#   ./tools/launch.ps1 -Bots                         local match vs 3 bots (game's debug mode);
#                                                    drive them with the debug keys
#   ./tools/launch.ps1 -Bots -Autoplay -Rounds 1 -Quit -Wait
#                                                    unattended test match; prints the mod log
#   -NewItems                                        testing: the briefcase only holds our items (Moonshine,
#                                                    Liquid Courage, Round on the House) and autoplay uses them
#   -Flags new-items=round_on_the_house              the same with only the items named (keys in last_call/bar/items.gd
#                                                    and russian_roulette/items/catalog.gd); me-first=1: your seat starts
#   -Flags no-liquid,liquid-swatches                 any other --blackout-* testing flags
#   -Sandbox a                                       play in a copy of the game under .tools/sandbox/a, with its
#                                                    own mod install, settings and logs: your real install and a
#                                                    running game are left alone. Different names run side by side.
#   -Sound                                           test runs (-Sandbox or -Autoplay) are silent; this isn't
#   -Show                                            sandbox runs are out of sight, on a desktop of their own
#                                                    (Start-Unseen); this one gets an ordinary window (so does -Play)
#   -Speed 3                                         run the match three times as fast
#   -Screenshots 8                                   save the first 8 callouts (and the final tab) to
#                                                    %APPDATA%\Godot\app_userdata\Buckshot Roulette\screenshots
[CmdletBinding()]
param(
    [switch]$Install,
    [switch]$Bots,
    [switch]$Autoplay,
    [switch]$Play,
    [int]$Rounds = 0,
    [int]$Seed = -1,
    [switch]$Quit,
    [int]$Screenshots = 0,
    [switch]$NewItems,
    [switch]$Wait,
    [string[]]$Flags = @(),
    [int]$TimeoutSeconds = 900,
    [double]$Speed = 0,
    [switch]$Sound,
    [switch]$Show,
    [string]$Sandbox,
    [string]$GameDir
)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
$Background = $Sandbox -and -not $Show -and -not $Play
if ($Sandbox) {
    # Hard links, so a sandbox takes no space (a plain copy if .tools is on another drive).
    $box = Join-Path $RepoRoot ".tools/sandbox/$Sandbox"
    $boxGame = Join-Path $box 'game'
    New-Item -ItemType Directory -Force $boxGame, (Join-Path $box 'appdata') | Out-Null
    foreach ($f in 'Buckshot Roulette.exe', 'steam_api64.dll') {
        $to = Join-Path $boxGame $f
        if (Test-Path $to) { continue }
        try { New-Item -ItemType HardLink -Path $to -Target (Join-Path $GameDir $f) -ErrorAction Stop | Out-Null }
        catch { Copy-Item (Join-Path $GameDir $f) $to }
    }
    $GameDir = (Resolve-Path $boxGame).Path
    $exePath = Join-Path $GameDir 'Buckshot Roulette.exe'
    Get-Process -Name 'Buckshot Roulette' -ErrorAction SilentlyContinue | Where-Object Path -eq $exePath | Stop-Process -Force
    $env:APPDATA = (Resolve-Path (Join-Path $box 'appdata')).Path
    $UserDataDir = Join-Path $env:APPDATA 'Godot/app_userdata/Buckshot Roulette'
    $ModLog = Join-Path $UserDataDir 'blackout_roulette.log'
    # Always the current mod/, installed the way install.ps1 does but without stopping other games.
    & (Join-Path $RepoRoot 'packaging/install.ps1') -Source (Join-Path $RepoRoot 'mod') -GameDir $GameDir -KeepGameRunning
}
elseif ($Install) { & "$PSScriptRoot/install.ps1" -GameDir $GameDir } else { Stop-Game }

# In quotes it's all one string: "mode=russian_roulette,mutations=last_call,double_barrel" is two flags.
$Flags = @($Flags -split ',(?=[\w-]+=)')
if ($Play) {
    $Bots = $Autoplay = $Sound = $true
    $Flags = @($Flags | Where-Object { $_ }) + 'play'
    if (-not ($Flags -like 'mutations=*')) { $Flags += 'mutations=last_call,double_barrel' }
}
$modArgs = @()
if ($Bots) { $modArgs += '--blackout-bots' }
if ($Autoplay) { $modArgs += '--blackout-autoplay' }
if ($Rounds -gt 0) { $modArgs += "--blackout-rounds=$Rounds" }
if ($Seed -ge 0) { $modArgs += "--blackout-seed=$Seed" }
if ($Quit) { $modArgs += '--blackout-quit' }
if ($NewItems) { $modArgs += '--blackout-new-items' }
if ($Screenshots -gt 0) { $modArgs += "--blackout-screenshots=$Screenshots" }
if ($Speed -gt 0) { $modArgs += "--blackout-speed=$Speed" }
foreach ($f in $Flags) { $modArgs += "--blackout-$f" }
if ($Background) { $modArgs += '--blackout-background' }
$argList = @()
if ($modArgs) { $argList = @('--') + $modArgs }
# Nobody wants to hear four games at once.
if (($Sandbox -or $Autoplay) -and -not $Sound) { $argList = @('--audio-driver', 'Dummy') + $argList }

if ($Background) { $argList = @('--windowed', '--resolution', '960x540') + $argList }

# Launching the exe directly (not through Steam) needs the app id for Steam's API.
$env:SteamAppId = $SteamAppId
$exe = Join-Path $GameDir 'Buckshot Roulette.exe'
Write-Host "Launching $exe $($argList -join ' ')"
$p = if ($Background) { Start-Unseen $exe $GameDir $argList }
     elseif ($argList) { Start-Process -FilePath $exe -WorkingDirectory $GameDir -ArgumentList $argList -PassThru }
     else { Start-Process -FilePath $exe -WorkingDirectory $GameDir -PassThru }

if ($Wait) {
    $null = $p.Handle # or its exit code is gone with it
    if (-not $p.WaitForExit($TimeoutSeconds * 1000)) {
        Write-Warning "Still running after $TimeoutSeconds s; stopping it."
        Stop-Process -Id $p.Id -Force
    }
    elseif ($p.ExitCode -ne 0) { Write-Warning ('CRASHED: the game exited with 0x{0:X8}.' -f $p.ExitCode) }
    Write-Host "`n--- $ModLog ---"
    if (Test-Path $ModLog) { Get-Content $ModLog } else { Write-Warning 'No mod log: the mod did not load.' }
    $errors = Select-String -Path (Join-Path $UserDataDir 'logs/godot.log') -Pattern 'SCRIPT ERROR|Parse Error|BlackoutRoulette.*FAILED' -ErrorAction SilentlyContinue
    if ($errors) { Write-Host "`n--- script errors in godot.log ---"; $errors | ForEach-Object { $_.Line } | Select-Object -First 40 }
}
