# Starts the game with the mod. Steam must be running.
#
#   ./tools/launch.ps1 -Install                     reinstall from mod/, then launch normally
#   ./tools/launch.ps1 -Bots                         local match vs 3 bots (game's debug mode);
#                                                    drive them with the debug keys
#   ./tools/launch.ps1 -Bots -Autoplay -Rounds 1 -Quit -Wait
#                                                    unattended test match; prints the mod log
#   -NewItems                                        testing: the briefcase only holds our items (Moonshine,
#                                                    Liquid Courage, Round on the House) and autoplay uses them
#   -Flags new-items=round_on_the_house              the same with only the items named (keys in core/items.gd)
#   -Flags no-liquid,liquid-swatches                 any other --blackout-* testing flags
#   -Screenshots 8                                   save the first 8 callouts (and the final tab) to
#                                                    %APPDATA%\Godot\app_userdata\Buckshot Roulette\screenshots
[CmdletBinding()]
param(
    [switch]$Install,
    [switch]$Bots,
    [switch]$Autoplay,
    [int]$Rounds = 0,
    [int]$Seed = -1,
    [switch]$Quit,
    [int]$Screenshots = 0,
    [switch]$NewItems,
    [switch]$Wait,
    [string[]]$Flags = @(),
    [int]$TimeoutSeconds = 900,
    [string]$GameDir
)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
if ($Install) { & "$PSScriptRoot/install.ps1" -GameDir $GameDir } else { Stop-Game }

$modArgs = @()
if ($Bots) { $modArgs += '--blackout-bots' }
if ($Autoplay) { $modArgs += '--blackout-autoplay' }
if ($Rounds -gt 0) { $modArgs += "--blackout-rounds=$Rounds" }
if ($Seed -ge 0) { $modArgs += "--blackout-seed=$Seed" }
if ($Quit) { $modArgs += '--blackout-quit' }
if ($NewItems) { $modArgs += '--blackout-new-items' }
if ($Screenshots -gt 0) { $modArgs += "--blackout-screenshots=$Screenshots" }
foreach ($f in $Flags) { $modArgs += "--blackout-$f" }
$argList = @()
if ($modArgs) { $argList = @('--') + $modArgs }

# Launching the exe directly (not through Steam) needs the app id for Steam's API.
$env:SteamAppId = $SteamAppId
$exe = Join-Path $GameDir 'Buckshot Roulette.exe'
Write-Host "Launching $exe $($argList -join ' ')"
$p = if ($argList) { Start-Process -FilePath $exe -WorkingDirectory $GameDir -ArgumentList $argList -PassThru }
     else { Start-Process -FilePath $exe -WorkingDirectory $GameDir -PassThru }

if ($Wait) {
    if (-not $p.WaitForExit($TimeoutSeconds * 1000)) {
        Write-Warning "Still running after $TimeoutSeconds s; stopping it."
        Stop-Process -Id $p.Id -Force
    }
    Write-Host "`n--- $ModLog ---"
    if (Test-Path $ModLog) { Get-Content $ModLog } else { Write-Warning 'No mod log: the mod did not load.' }
    $errors = Select-String -Path (Join-Path $UserDataDir 'logs/godot.log') -Pattern 'SCRIPT ERROR|Parse Error|BlackoutRoulette.*FAILED' -ErrorAction SilentlyContinue
    if ($errors) { Write-Host "`n--- script errors in godot.log ---"; $errors | ForEach-Object { $_.Line } | Select-Object -First 40 }
}
