# Opens a window with the mod's items on a table, lit and graded like the game, liquids live
# (tools/item_showcase.gd; the keys are listed there and on screen). Needs Godot 4.1.1
# (get-godot.ps1); no game install.
#   ./tools/showcase.ps1          the window
#   ./tools/showcase.ps1 -Shots   save stills to .tools/showcase/ and quit
[CmdletBinding()]
param([switch]$Shots)
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$godotArgs = @('--path', $RepoRoot, '--resolution', '1280x720', '--script', 'res://tools/item_showcase.gd')
if ($Shots) {
    $out = Join-Path $RepoRoot '.tools/showcase'
    if (Test-Path $out) { Get-ChildItem $out -Filter '*.png' | Remove-Item }
    $godotArgs += @('--', 'shots')
    & $GodotExe @godotArgs 2>&1 | Where-Object { $_ -match 'ERROR|error|saved' }
} else {
    Start-Process $GodotExe -ArgumentList $godotArgs
}
