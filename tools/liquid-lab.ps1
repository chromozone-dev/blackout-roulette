# Renders the sloshing liquid outside the game (tools/liquid_lab.gd) and turns the frames into
# GIFs plus a contact sheet in .tools/liquid_lab/. Needs Godot 4.1.1 (get-godot.ps1) and Pillow.
#   ./tools/liquid-lab.ps1              all scenarios: shake, tip, drink
#   ./tools/liquid-lab.ps1 shake drink  just those
[CmdletBinding()]
param([Parameter(ValueFromRemainingArguments)][string[]]$Scenarios = @())
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$out = Join-Path $RepoRoot '.tools/liquid_lab'
if (Test-Path $out) { Get-ChildItem $out -Filter '*.png' | Remove-Item }
$godotArgs = @('--path', $RepoRoot, '--resolution', '360x360', '--script', 'res://tools/liquid_lab.gd')
if ($Scenarios) { $godotArgs += @('--') + $Scenarios }
& $GodotExe @godotArgs 2>&1 | Where-Object { $_ -match 'ERROR|error' } | Select-Object -First 20

python (Join-Path $PSScriptRoot 'frames_to_gif.py') $out
