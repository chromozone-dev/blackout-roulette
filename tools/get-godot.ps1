# Downloads the Godot build that matches the game's engine (4.1.1) into .tools/godot.
# Used to run the unit tests and to open the repo in the editor. Not needed to play.
[CmdletBinding()]
param([switch]$Force)
. "$PSScriptRoot/common.ps1"

$dir = Join-Path $RepoRoot '.tools/godot'
if ((Test-Path $GodotExe) -and -not $Force) { Write-Host "Godot $GodotVersion already at $GodotExe"; return }

New-Item -ItemType Directory -Force $dir | Out-Null
$zip = Join-Path $dir 'godot.zip'
$url = "https://github.com/godotengine/godot/releases/download/$GodotVersion-stable/Godot_v$GodotVersion-stable_win64.exe.zip"
Write-Host "Downloading $url"
Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
Expand-Archive -Path $zip -DestinationPath $dir -Force
Remove-Item $zip
Write-Host "Godot $GodotVersion ready: $GodotExe"
