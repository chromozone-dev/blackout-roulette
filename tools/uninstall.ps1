# Removes the mod from the game folder (packaging/uninstall.ps1, same as the release zip's
# Uninstall.cmd).
[CmdletBinding()]
param([string]$GameDir)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
& (Join-Path $RepoRoot 'packaging/uninstall.ps1') -GameDir $GameDir
