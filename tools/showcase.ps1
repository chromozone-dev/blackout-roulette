# Opens a window with the mod's items and guns on a table, lit and graded like the game, liquids live
# (tools/item_showcase.gd; the keys are listed there and on screen). Needs Godot 4.1.1
# (get-godot.ps1). The guns' sounds are read from the installed game; without it, they're silent.
#   ./tools/showcase.ps1          the window
#   ./tools/showcase.ps1 -Shots   save stills to .tools/showcase/ and quit (what it printed is in log.txt there)
#   ./tools/showcase.ps1 -Shots -Only revolver   just one's (double_barrel, revolver, gun_oil, ...: GUNS there)
[CmdletBinding()]
param([switch]$Shots, [string]$Only = '')
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$godotArgs = @('--path', $RepoRoot, '--resolution', '1280x720', '--script', 'res://tools/item_showcase.gd')
$showcaseArgs = @('--')
try { $showcaseArgs += "game=$(Join-Path (Find-GameDir) 'Buckshot Roulette.exe')" } # for the gun's sounds
catch { Write-Host "Buckshot Roulette isn't installed here: the gun is silent." }
if ($Shots) {
    $out = Join-Path $RepoRoot '.tools/showcase'
    if (Test-Path $out) { Get-ChildItem $out -Filter "$Only*.png" | Remove-Item }
    $godotArgs = @('--audio-driver', 'Dummy') + $godotArgs + $showcaseArgs + @('shots') # silent
    if ($Only) { $godotArgs += "only=$Only" }
    # Through a batch file, for the output: Godot 4.1 can't be told where to log.
    New-Item -ItemType Directory -Force $out | Out-Null
    $run = Join-Path $out "run$Only.cmd"
    $log = Join-Path $out "log$Only.txt"
    $line = (@($GodotExe) + $godotArgs | ForEach-Object { "`"$_`"" }) -join ' '
    Set-Content $run "@$line > `"$log`" 2>&1" -Encoding ascii
    $p = Start-Unseen $env:ComSpec $RepoRoot @('/c', $run)
    if (-not $p.WaitForExit(120000)) { taskkill /T /F /PID $p.Id | Out-Null; Write-Warning 'The showcase hung; stopped it.' }
    Get-Content $log | Select-String 'ERROR' -Context 0, 1 | Select-Object -First 20
    Get-ChildItem $out -Filter "$Only*.png" | ForEach-Object { "saved $($_.FullName)" }
} else {
    Start-Process $GodotExe -ArgumentList (($godotArgs + $showcaseArgs) | ForEach-Object { "`"$_`"" })
}
