# Opens a window with the mod's items and the double barrel on a table, lit and graded like the game, liquids live
# (tools/item_showcase.gd; the keys are listed there and on screen). Needs Godot 4.1.1
# (get-godot.ps1). The gun's sounds are read from the installed game; without it, it's silent.
#   ./tools/showcase.ps1          the window
#   ./tools/showcase.ps1 -Shots   save stills to .tools/showcase/ and quit
[CmdletBinding()]
param([switch]$Shots)
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$godotArgs = @('--path', $RepoRoot, '--resolution', '1280x720', '--script', 'res://tools/item_showcase.gd')
$showcaseArgs = @('--')
try { $showcaseArgs += "game=$(Join-Path (Find-GameDir) 'Buckshot Roulette.exe')" } # for the gun's sounds
catch { Write-Host "Buckshot Roulette isn't installed here: the gun is silent." }
if ($Shots) {
    $out = Join-Path $RepoRoot '.tools/showcase'
    if (Test-Path $out) { Get-ChildItem $out -Filter '*.png' | Remove-Item }
    $godotArgs = @('--audio-driver', 'Dummy') + $godotArgs + $showcaseArgs + @('shots') # silent
    $p = Start-Unseen $GodotExe $RepoRoot ($godotArgs + @('--log-file', (Join-Path $out 'log.txt')))
    if (-not $p.WaitForExit(90000)) { Stop-Process -Id $p.Id -Force; Write-Warning 'The showcase hung; stopped it.' }
    Get-ChildItem $out -Filter '*.png' | ForEach-Object { "saved $($_.FullName)" }
} else {
    Start-Process $GodotExe -ArgumentList (($godotArgs + $showcaseArgs) | ForEach-Object { "`"$_`"" })
}
