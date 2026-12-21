# Installs the mod from this repo's mod/ into the game folder (packaging/install.ps1 does the
# work; the release zip's Install.cmd runs the same script). tools/uninstall.ps1 removes it.
[CmdletBinding()]
param([string]$GameDir)
. "$PSScriptRoot/common.ps1"

if (-not $GameDir) { $GameDir = Find-GameDir }
& (Join-Path $RepoRoot 'packaging/install.ps1') -Source (Join-Path $RepoRoot 'mod') -GameDir $GameDir
