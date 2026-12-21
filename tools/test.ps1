# Runs the unit tests (core rules engine) on Godot 4.1.1 headless. No game needed.
[CmdletBinding()]
param()
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
& $GodotExe --headless --path $RepoRoot --script res://tests/run_tests.gd
exit $LASTEXITCODE
