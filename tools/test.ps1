# Runs the unit tests (core rules engine) on Godot 4.1.1 headless. No game needed.
[CmdletBinding()]
param()
. "$PSScriptRoot/common.ps1"

if (-not (Test-Path $GodotExe)) { & "$PSScriptRoot/get-godot.ps1" }
$broken = 0
& $GodotExe --headless --path $RepoRoot --script res://tests/run_tests.gd 2>&1 | ForEach-Object {
    if ("$_" -match 'SCRIPT ERROR') { $broken++ }
    "$_"
}
if ($LASTEXITCODE) { exit $LASTEXITCODE }
# An error stops a test halfway without failing it.
if ($broken) { Write-Host "FAILED: $broken script errors above"; exit 1 }
