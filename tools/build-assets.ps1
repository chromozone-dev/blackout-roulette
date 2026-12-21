# Rebuilds the mod's 3D assets from assets/src with Blender (headless) and Pillow:
#   mod/assets/moonshine.glb        loaded by the mod at runtime
#   assets/build/moonshine.blend    open it in Blender to look at or tweak by hand
#   assets/build/moonshine_preview.png
# Set BLENDER_EXE if Blender isn't in the usual places.
[CmdletBinding()]
param()
. "$PSScriptRoot/common.ps1"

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

$build = Join-Path $RepoRoot 'assets/build'
python (Join-Path $RepoRoot 'assets/src/moonshine_textures.py') $build
if ($LASTEXITCODE) { throw 'texture build failed (pip install pillow?)' }

& $blender -b --factory-startup --python (Join-Path $RepoRoot 'assets/src/moonshine_model.py') -- `
    $build (Join-Path $RepoRoot 'mod/assets/moonshine.glb') (Join-Path $build 'moonshine_preview.png') (Join-Path $build 'moonshine.blend')
if ($LASTEXITCODE) { throw 'Blender build failed' }
