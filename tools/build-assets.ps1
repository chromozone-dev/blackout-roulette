# Rebuilds the mod's 3D assets from assets/src with Blender (headless) and Pillow. For each
# model ($models below):
#   mod/assets/<model>.glb          loaded by the mod at runtime
#   assets/build/<model>.blend      open it in Blender to look at or tweak by hand
#   assets/build/<model>_preview.png
#   mod/assets/<model>_*.wav        its sounds (assets/src/item_sounds.py, plain Python)
# and mod/assets/paper.png, what Last Call prints on (-Only paper).
# Pass -Only courage to rebuild one, -SoundsOnly to skip the models (no Blender needed). Set BLENDER_EXE if Blender isn't in the usual places.
[CmdletBinding()]
param([string[]]$Only = @(), [switch]$SoundsOnly)
. "$PSScriptRoot/common.ps1"

$models = @('moonshine', 'courage', 'house', 'shotgun', 'revolver', 'gun_oil', 'loose_round', 'bad_penny', 'dentists_mirror', 'toe_tag', 'dice', 'cards', 'peephole', 'rabbits_foot', 'pliers', 'pot', 'paper')
$silent = @('revolver', 'gun_oil', 'loose_round', 'bad_penny', 'dentists_mirror', 'toe_tag', 'dice', 'cards', 'peephole', 'rabbits_foot', 'pliers', 'pot', 'paper') # their sounds are all the game's own
if ($Only.Count) { $models = $Only }

$sounds = @(if ($Only.Count) { $Only } else { $models + 'beer' }) | Where-Object { $_ -notin $silent } # the beer only has a pour
if ($sounds) {
    python (Join-Path $RepoRoot 'assets/src/item_sounds.py') (Join-Path $RepoRoot 'mod/assets') @sounds
    if ($LASTEXITCODE) { throw 'sounds failed' }
}
if ($SoundsOnly) { return }
if ('paper' -in $models) {
    python (Join-Path $RepoRoot 'assets/src/paper_texture.py') (Join-Path $RepoRoot 'mod/assets')
    if ($LASTEXITCODE) { throw 'the paper failed' }
    $models = @($models | Where-Object { $_ -ne 'paper' })
    if (-not $models) { return }
}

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
