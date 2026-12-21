# Rebuilds the mod's 3D assets from assets/src with Blender (headless) and Pillow. For each
# model (moonshine, courage, house):
#   mod/assets/<model>.glb          loaded by the mod at runtime
#   assets/build/<model>.blend      open it in Blender to look at or tweak by hand
#   assets/build/<model>_preview.png
# Pass -Only courage to rebuild one. Set BLENDER_EXE if Blender isn't in the usual places.
[CmdletBinding()]
param([string[]]$Only = @())
. "$PSScriptRoot/common.ps1"

$models = @('moonshine', 'courage', 'house')
if ($Only.Count) { $models = $Only }

$blender = $env:BLENDER_EXE
if (-not $blender) {
    $blender = @(
        (Get-Command blender -ErrorAction SilentlyContinue).Source
        Get-ChildItem 'C:\Program Files\Blender Foundation\*\blender.exe' -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | ForEach-Object FullName
        Get-SteamLibraries | ForEach-Object { Join-Path $_ 'steamapps/common/Blender/blender.exe' }
    ) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}
if (-not $blender) { throw 'Blender not found. Set BLENDER_EXE.' }

$src = Join-Path $RepoRoot 'assets/src'
$build = Join-Path $RepoRoot 'assets/build'
foreach ($m in $models) {
    python (Join-Path $src "$($m)_textures.py") $build
    if ($LASTEXITCODE) { throw "$m textures failed (pip install pillow?)" }
    & $blender -b --factory-startup --python (Join-Path $src "$($m)_model.py") -- `
        $build (Join-Path $RepoRoot "mod/assets/$m.glb") (Join-Path $build "$($m)_preview.png") (Join-Path $build "$m.blend")
    if ($LASTEXITCODE) { throw "$m model failed" }
}
