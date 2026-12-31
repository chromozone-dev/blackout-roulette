# Development

```powershell
./tools/install.ps1                      # install from this repo's mod/ (game found in Steam)
./tools/uninstall.ps1                    # remove it
./tools/package.ps1                      # the release zip, in dist/
```

```powershell
./tools/get-godot.ps1                    # Godot 4.1.1 (the game's engine) into .tools/, once
./tools/test.ps1                         # unit tests for the rules engine, no game needed
./tools/balance.ps1                      # simulated games: sips and shots per player, and from which rules;
                                         # -Preset casual, -Charges 5, -DoubleBarrel, -Mode russian_roulette
                                         # or liars_dice or liars_deck
                                         # tools/replay_log.gd does it with the log of a real match
./tools/pace.ps1                         # a whole bot match with each mix of mutations, side by side:
                                         # script errors, and how long the round took
./tools/gun-shots.ps1                    # screenshots of the double barrel in use, in .tools/gun-shots

./tools/launch.ps1 -Install              # reinstall from mod/ and start the game
./tools/launch.ps1 -Install -Play        # play against 3 bots yourself, every mutation on
./tools/launch.ps1 -Install -Bots        # local match vs 3 bots, no lobby

# Test matches: -Sandbox plays in a copy of the game with its own install and settings, on a
# hidden desktop, so it leaves yours alone and never shows up or takes the mouse (-Show brings
# it on screen). Different names run side by side.
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Rounds 1 -Quit -Wait
                                         # unattended test match; prints the mod log
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -NewItems -Screenshots 1 -Wait
                                         # only our items in the briefcase; screenshots of each drink
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Flags pour -Screenshots 1 -Wait
                                         # everyone pours drinks out; your seat with the X key
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Speed 3 -Flags "mutations=last_call,double_barrel"
                                         # a chosen mix of mutations
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Flags "mode=russian_roulette,mutations=none"
                                         # another gamemode
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Screenshots 3 -Flags "mode=liars_dice,shots=dice_turn"
                                         # Liar's Dice, with the pictures whose names start like that;
                                         # me-liar=1: your seat calls every bid (its bot hardly ever does);
                                         # spot-on=1: the first bid is spot on, and called;
                                         # new-items=peephole (or rabbits_foot, pliers): only that item, used as soon as possible
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Screenshots 3 -Flags "mode=liars_deck,shots=deck_"
                                         # Liar's Deck. rig=chaos (or master, joker, ace...): every first card is
                                         # that one, and called (many=3: three of them); live=1: every pull goes off; ring=1: after Chaos
                                         # everyone shoots the next one, so with live=1 nobody's left;
                                         # clicks=3: everyone's gun has clicked three times to begin with.
                                         # shots=says: what they say, in either of the two
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Screenshots 1 -Flags "mode=russian_roulette,me-first=1,new-items=gun_oil"
                                         # only that item in the briefcase, your seat first, pictures of its use;
                                         # with shots=grab: everyone's hands taking it out of the briefcase;
                                         # live=1: five live rounds go in, for a look at one in the mirror
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Flags late-mode=russian_roulette
                                         # changing over to it once the match is up, as a client does
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Screenshots 3 -Flags menu=20
                                         # opens the game's menu (Esc) after 20 seconds: pictures before, under and after it;
                                         # tab=30: Last Call's tab after 30 seconds; pot=9: the glass as if it had 9 sips in it
./tools/launch.ps1 -Sandbox a -Bots -Autoplay -Flags "mutations=double_barrel,both=1"
                                         # bots fire both barrels whenever they can
./tools/launch.ps1 -Sandbox a -Play -Flags intro
                                         # with the game's intro, which bot matches skip
./tools/build-assets.ps1                 # rebuild mod/assets/*.glb (Blender, Pillow); -Only courage
                                         # -SoundsOnly rebuilds just the .wav files
./tools/liquid-lab.ps1                   # render the sloshing liquid outside the game: GIFs in
                                         # .tools/liquid_lab (shake, tip, drink, swatch)
./tools/showcase.ps1                     # the items, guns, dice and cards in a window, graded like the game;
                                         # -Shots saves stills to .tools/showcase and quits.
                                         # The guns use the installed game's own sounds,
                                         # read while it runs and never copied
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

How the pieces fit together, and how to add a gamemode or a mutation: [sdk.md](sdk.md). The details:

- `override.cfg` next to the exe adds an autoload, `mod/blackout_roulette.gd`. Godot reads
  `override.cfg` at startup, so the game files themselves are never modified.
- On startup the mod swaps six of the game's multiplayer scripts for subclasses
  (`mod/sdk/hooks/`, via `take_over_path`). They report shots, item use, loads, round wins and the
  end of the match, then call the original code.
- **The referee** (`mod/mutations/last_call/buckshot/referee.gd`) turns events into calls, with
  `mod/sdk/gun/shell_tracker.gd` for each player's odds and what they know (magnifying glass, burner
  phone, inverters). Pure GDScript with no game nodes, unit-tested in `tests/`.
- **New items** are listed in `mod/mutations/last_call/bar/items.gd`. Moonshine takes the game's unused item slot 7
  (singleplayer's expired medicine, which multiplayer ships but never hands out); Liquid Courage
  and Round on the House get new ids 11 and 12. The game sizes most per-id arrays from its item
  list, which the installer extends; the game-state hook widens the one fixed-size array.
  `drink_item.gd` next to it builds each item at runtime from the beer: the table scene, the
  hand props and the use animations (the beer's, minus the shotgun rack). Anything random or
  hidden is decided by the host and stamped on the game's own packets, so every player applies
  the same result: the Moonshine roll on the item packet, a Liquid Courage save on the shot.
- **Sloshing liquid** (`mod/sdk/fx/liquid.gd`, math in `liquid_math.gd`): the
  liquid mesh fills the whole container and a shader cuts it off at a surface plane, drawing
  the inside faces seen through the cut as the liquid's top. A damped spring tilts that plane
  when the container accelerates, and its height is chosen so the amount stays the same at any
  tilt. `fill` is animated to drain it. Any container works: give its mesh a material named
  `liquid` that fills the inside, then `Liquid.new().pour_into(mesh_instance, Liquid.material(...), fill)`.
- **Double Barrel:** the game always fires the first shell of its queue. The player's request says
  which barrel, and the host moves that shell to the front before the game answers, then stamps the
  barrel on the answer (`barrels.gd` in `mod/mutations/double_barrel/buckshot/`). `barrel_tracker.gd` works out the odds
  per barrel. `../gun/double_barrel_gun.gd` hides the pump shotgun, puts our model on the
  same nodes and turns the pump stroke into the gun breaking open. `table_reload.gd` loads it in
  view while it lies on the table. Its shells are the game's unmarked ones, since what is in the gun
  is secret.
- **Assets:** `assets/src/` holds the scripts that make the models: `<model>_textures.py`
  (Pillow) and `<model>_model.py` (headless Blender: the model, GLB export, a preview render and
  `assets/build/<model>.blend` to open and tweak by hand), for `moonshine`, `courage` (the flask),
  `house` (the tray and shot glass), `shotgun` (the double barrel) and `cards` among others. `blender_kit.py` and `texkit.py` hold the shared parts.
- **Sounds:** `assets/src/item_sounds.py` synthesises each item's four sounds (picked up, put
  down, used in first and third person) in plain Python, with `soundkit.py` for the shared parts.
  The game takes them from the item resource; `sdk/fx/wav.gd` loads them, as Godot 4.1 can't load
  loose audio files itself. The use sounds follow the animation times in `drink_item.gd`: change
  one, change the other. `./tools/showcase.ps1` plays them (Space).
- **The double barrel's sounds:** the game's shotgun recordings have the pump's rack in them, so
  `double_barrel_gun.gd` hushes those speakers only while the barrels move and `gun_sounds.gd` plays
  instead: layers of the game's own gun recordings (from its files, never copied) over a thump of
  ours. If those files ever move, the pump's sound stays. To hear
  what a test match sounded like without playing it aloud, add `-Flags record` (and `-Speed 1`):
  it saves `record.wav` in the game's user folder and logs when the barrels move. The recording can
  run seconds behind the log, so find sounds by their shape, not by the clock.
  The game's speakers are `AudioStreamPlayer2D`: a plain player is about 9 dB louder at the same
  volume, so play anything meant to match them on a 2D one too.
- After a game update, check `mod/sdk/table.gd` (the only place that knows the game's node layout),
  the hook targets in `blackout_roulette.gd`, and the method signatures in `sdk/hooks/`.

```
mod/                     the mod; see sdk.md for what is where
  assets/                the items' models and sounds, built by tools/build-assets.ps1
assets/src/              the scripts that make the models, textures and sounds
tests/                   unit tests (Godot 4.1.1 headless)
tools/                   install, uninstall, launch, test, balance, package, get-godot, build-assets
packaging/               the release zip's installer (Install.cmd, Uninstall.cmd) and README
```

The decompiled game for reference lives outside the repo in `E:\Projects\_buckshot-reference`
(`tools/pck_extract.py` there dumps the game's pack). Never commit game files.
