# Development

```powershell
./tools/install.ps1                      # install from this repo's mod/ (game found in Steam)
./tools/uninstall.ps1                    # remove it
./tools/package.ps1                      # the release zip, in dist/
```

```powershell
./tools/get-godot.ps1                    # Godot 4.1.1 (the game's engine) into .tools/, once
./tools/test.ps1                         # unit tests for the rules engine, no game needed
./tools/balance.ps1                      # simulated rounds: sips per player, and from which rules;
                                         # -Preset casual, -Charges 5

./tools/launch.ps1 -Install              # reinstall from mod/ and start the game
./tools/launch.ps1 -Install -Bots        # local match vs 3 bots, no lobby
./tools/launch.ps1 -Install -Bots -Autoplay -Rounds 1 -Quit -Wait
                                         # unattended test match; prints the mod log
./tools/launch.ps1 -Install -Bots -Autoplay -NewItems -Screenshots 1 -Wait
                                         # only our items in the briefcase; screenshots of each drink
./tools/launch.ps1 -Install -Bots -Autoplay -Flags pour -Screenshots 1 -Wait
                                         # everyone pours drinks out; your seat with the X key
./tools/build-assets.ps1                 # rebuild mod/assets/*.glb (Blender, Pillow); -Only courage
                                         # -SoundsOnly rebuilds just the .wav files
./tools/liquid-lab.ps1                   # render the sloshing liquid outside the game: GIFs in
                                         # .tools/liquid_lab (shake, tip, drink, swatch)
./tools/showcase.ps1                     # the items on a table in a window, graded like the game;
                                         # -Shots saves stills to .tools/showcase and quits
```

Bot mode is the game's own debug mode (`mp_debugging`). In it the game sends nothing over the
network, and you are the host. Without `-Autoplay` the bots only move on the game's debug keys.

Logs: `%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.log` (the mod: hooks,
events, every call) and `logs\godot.log` next to it (the game, script errors).

## Releases

Commits on `main` follow [Conventional Commits](https://www.conventionalcommits.org): `feat:`
bumps the minor version, `fix:` the patch, anything else (`chore:`, `docs:`, `test:`) isn't
released. Pull request titles are checked, since squash merges use them as the commit.

- **CI** (`.github/workflows/ci.yml`): tests and builds the zip on every push and PR; the zip is
  a workflow artifact for a week.
- **Release PR** (`release-please.yml`): keeps a PR open that bumps `VERSION` in
  `mod/blackout_roulette.gd` and updates `CHANGELOG.md`. Merge it to release.
- **Release** (`release.yml`): on the new `v*` tag, tests, builds the zip, attaches it to the
  GitHub release and uploads it to Nexus Mods as a new version of the main file.

The zip (`tools/package.ps1`) holds the mod and `Install.cmd`/`Uninstall.cmd`, which run
`packaging/install.ps1` and `packaging/uninstall.ps1`: the same scripts `tools/install.ps1`
uses. `override.cfg` needs the mod's absolute path, so it can't ship prebuilt in the zip.

Nexus setup, once: create the mod page and upload the first zip by hand (the API only adds
versions to an existing file). Then, on the repo's `nexus-mods` environment, set the secret
`NEXUSMODS_API_KEY` and the variables `NEXUS_MOD_ID` and `NEXUS_FILE_ID` (Files tab → Advanced).

## How it works

- `override.cfg` next to the exe adds an autoload, `mod/blackout_roulette.gd`. Godot reads
  `override.cfg` at startup, so the game files themselves are never modified.
- On startup the mod swaps six of the game's multiplayer scripts for subclasses
  (`mod/game/hooks/`, via `take_over_path`). They report shots, item use, loads, round wins and the
  end of the match, then call the original code.
- `mod/core/` is the referee, pure GDScript with no game nodes. It works out each player's odds
  and what they know (magnifying glass, burner phone, inverters), and turns events into calls.
  It's unit-tested in `tests/`.
- **New items** are listed in `mod/core/items.gd`. Moonshine takes the game's unused item slot 7
  (singleplayer's expired medicine, which multiplayer ships but never hands out); Liquid Courage
  and Round on the House get new ids 11 and 12. The game sizes most per-id arrays from its item
  list, which the installer extends; the game-state hook widens the one fixed-size array.
  `mod/game/items/drink_item.gd` builds each item at runtime from the beer: the table scene, the
  hand props and the use animations (the beer's, minus the shotgun rack). Anything random or
  hidden is decided by the host and stamped on the game's own packets, so every player applies
  the same result: the Moonshine roll on the item packet, a Liquid Courage save on the shot.
- **Sloshing liquid** (`mod/game/fx/liquid.gd`, math in `mod/core/liquid_math.gd`): the
  liquid mesh fills the whole container and a shader cuts it off at a surface plane, drawing
  the inside faces seen through the cut as the liquid's top. A damped spring tilts that plane
  when the container accelerates, and its height is chosen so the amount stays the same at any
  tilt. `fill` is animated to drain it. Any container works: give its mesh a material named
  `liquid` that fills the inside, then `Liquid.new().pour_into(mesh_instance, Liquid.material(...), fill)`.
- **Assets:** `assets/src/` holds the scripts that make the models: `<model>_textures.py`
  (Pillow) and `<model>_model.py` (headless Blender: the model, GLB export, a preview render and
  `assets/build/<model>.blend` to open and tweak by hand), for `moonshine`, `courage` (the flask)
  and `house` (the tray and shot glass). `blender_kit.py` and `texkit.py` hold the shared parts.
- **Sounds:** `assets/src/item_sounds.py` synthesises each item's four sounds (picked up, put
  down, used in first and third person) in plain Python, with `soundkit.py` for the shared parts.
  The game takes them from the item resource; `game/fx/wav.gd` loads them, as Godot 4.1 can't load
  loose audio files itself. The use sounds follow the animation times in `drink_item.gd`: change
  one, change the other. `./tools/showcase.ps1` plays them (Space).
- `mod/game/table.gd` is the only place that knows the game's node layout. After a game update,
  check it, the hook targets in `blackout_roulette.gd`, and the method signatures in `hooks/`.

```
mod/
  blackout_roulette.gd   autoload: hooks, host refereeing, networking, match lifecycle
  core/                  rules engine (drinks, rules + presets, shell tracker, referee, tab),
                         items (the catalog), moonshine (the roll), courage, lobby (are items on?)
  game/                  game-bound: table (game access), hud, settings, autoplay, hooks/, items/
  assets/                the items' models and sounds, built by tools/build-assets.ps1
assets/src/              the scripts that make the models, textures and sounds
tests/                   unit tests (Godot 4.1.1 headless)
tools/                   install, uninstall, launch, test, balance, package, get-godot, build-assets
packaging/               the release zip's installer (Install.cmd, Uninstall.cmd) and README
```

The decompiled game for reference lives outside the repo in `E:\Projects\_buckshot-reference`
(`tools/pck_extract.py` there dumps the game's pack). Never commit game files.
