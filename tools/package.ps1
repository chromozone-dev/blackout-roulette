# Builds the release zip: dist/BlackoutRoulette-<version>.zip, holding
#   BlackoutRoulette-<version>/
#     Install.cmd, Uninstall.cmd (and the scripts they run), README.txt
#     BlackoutRoulette/          a copy of mod/
# The version is VERSION in mod/blackout_roulette.gd (release-please bumps it).
[CmdletBinding()]
param()
. "$PSScriptRoot/common.ps1"

$line = Select-String -Path (Join-Path $RepoRoot 'mod/blackout_roulette.gd') -Pattern '^const VERSION := "([^"]+)"'
if (-not $line) { throw 'No VERSION in mod/blackout_roulette.gd' }
$version = $line.Matches[0].Groups[1].Value
$name = "BlackoutRoulette-$version"

$dist = Join-Path $RepoRoot 'dist'
$stage = Join-Path $dist $name
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $stage $ModName) | Out-Null
Copy-Item (Join-Path $RepoRoot 'mod/*') (Join-Path $stage $ModName) -Recurse
$packaging = Join-Path $RepoRoot 'packaging'
foreach ($f in 'Install.cmd', 'Uninstall.cmd', 'install.ps1', 'uninstall.ps1', 'game.ps1') {
    Copy-Item (Join-Path $packaging $f) $stage
}
Copy-Item (Join-Path $RepoRoot 'LICENSE') (Join-Path $stage 'LICENSE.txt')
# Windows line endings: README.txt is read in Notepad, and the .cmd files need them.
$readme = (Get-Content (Join-Path $packaging 'README.txt') -Raw).Replace('{version}', $version) -replace "`r?`n", "`r`n"
[IO.File]::WriteAllText((Join-Path $stage 'README.txt'), $readme, (New-Object Text.UTF8Encoding $false))

$zip = Join-Path $dist "$name.zip"
if (Test-Path $zip) { Remove-Item $zip }
# Windows' bsdtar writes '/' separators (Compress-Archive may write '\').
& "$env:SystemRoot\System32\tar.exe" -a -cf $zip -C $dist $name
if ($LASTEXITCODE -ne 0) { throw "tar failed ($LASTEXITCODE)" }
Remove-Item $stage -Recurse -Force

Write-Host "Built $zip"
if ($env:GITHUB_OUTPUT) {
    "version=$version" >> $env:GITHUB_OUTPUT
    "zip=$zip" >> $env:GITHUB_OUTPUT
}
