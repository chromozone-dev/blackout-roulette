# Blackout Roulette: notes for agents

Buckshot Roulette multiplayer mod: gamemodes the host picks (Buckshot, Russian Roulette) and "mutations" switched on
on top: Last Call (the drinking game, in both) and Double Barrel (Buckshot only). Read README.md, docs/development.md and docs/sdk.md (the architecture) first.

- **Target:** game v2.2.0.6 (`GlobalVariables.currentVersion_nr` + hotfix), Godot **4.1.1**.
  Scripts must parse on 4.1.1: no `type_string`, no 4.2+ APIs. `tools/test.ps1` runs on 4.1.1.
- **Game source for reference:** `E:\Projects\_buckshot-reference\v2.2.0.6\raw` (plain .gd,
  dumped by `_buckshot-reference/tools/pck_extract.py`). Never copy game files into this repo.
- **Loading:** `override.cfg` autoload → `mod/blackout_roulette.gd`, which `take_over_path`s
  the game scripts listed in `HOOKS`. Hooks must match the original method signatures exactly
  and `await super()` when the original is a coroutine. Godot 4 doesn't call a parent's
  `_ready` implicitly, so don't override `_ready` in hooks.
- **Typing:** game nodes are untyped variables (`var p = ...`); calling game methods on a
  `Node`-typed variable fails to parse. Mod scripts are typed with the preloaded consts.
- **Architecture:** `sdk/` (the kit) ← `modes/<mode>/` (gamemodes) and `mutations/<mutation>/` (with one adapter per
  gamemode in `<mode>/adapter.gd`), listed in `catalog.gd`. Never branch on a mode or mutation id: what differs goes in an
  adapter, and mutations learn about each other only through what `annotate()` adds to events. `sdk/` and `ui/` name no mode or
  mutation (`tests/test_sdk.gd` checks). Hooks stay a few lines: report to the gamemode, apply its answer.
- **Authority:** only the host decides (`session.is_host()`); clients show what it sends (packet category `BlackoutRoulette`:
  `ack` client to host; `state` and `mutation` host to all; `sdk/session.gd`). A build is the version plus a hash of the mod's
  files (`sdk/build.gd`), so any two different builds keep off what everyone needs, even with the same VERSION. Bot mode is
  host + no network, so packets are covered only by `tests/test_network.gd`: extend it when they change.
- **Mutations:** ask `session.has(id)`; each must work without the others: Last Call off means no referee, tab or new items.
  Settled in `session.before_round()`, before the game rolls the first round's charges; never read `settings.mutations` in a
  match (someone may lack the mod). New one: docs/sdk.md, docs/mutations.md.
- **Double Barrel** (`mutations/double_barrel/`): `buckshot/barrels.gd` (protocol), `buckshot/barrel_tracker.gd` (odds),
  `buckshot/barrel_hud.gd`, `gun/double_barrel_gun.gd`. Gun space: +Y muzzle, +Z up, +X right, middle X 0.055, saw line Y 3.94, muzzle Y 6.86.
  `gun/table_reload.gd`: the reload on the table; its shells stay unmarked (no leaks). `HINGE`/`OPEN_ANGLE` are set so a
  shell clears the receiver (unit-tested). Both barrels kick harder through per-player copies of the recoil (`BOTH_KICK`).
  Animation libraries are shared between players: change them only through `sdk/fx/own_library.gd`.
  The pump's rack is baked into the game's foley oggs: the gun hushes them while the barrels move and plays `gun_sounds.gd`'s layers
  from a method track. `-Flags record` writes `record.wav` (lags the log by seconds). First person saws off a separate prop (`FP_FALLEN_TIPS`).
- **Russian Roulette** (`modes/russian_roulette/`): `cylinder.gd` (rules, pure) is the game's own shell list: six chambers, "blank" is an
  empty one, so items and packets work unchanged. `mode.gd` changes the target (always yourself), whose turn is next and when to load.
  `gun/looks.gd` takes the shotgun off every render layer (the game still shows and hides it) and hangs revolvers from it: `held.gd` per
  player, `table_gun.gd` for the load. Test: `-Flags "mode=russian_roulette,mutations=none"`; add `gun` for pictures, but that deals
  only shotgun tools, so no items turn up. While lying there the shotgun's own space has -X up, and it turns to face each player.
  Plate top is world Y 0.49: for the load the gun is held `NEARER` the camera and smaller, which looks the same but clears the table and
  the tray's box. The clamps are hidden, the pointer's collider is resized (`table_gun.gd`). The game's hand is shaped for the thin fore-end, so other players'
  guns get a `slimmed` grip and their index finger is moved `on_trigger` (`held.gd`).
- **Revolver** (`modes/russian_roulette/gun/`): `revolver.gd` (parts, moves), `revolver_sounds.gd`. Muzzle -Z, up +Y; each part's origin is its pivot. Its texture is
  baked in Blender (`assets/src/revolver_model.py`). Both guns share `sdk/fx/model.gd` and `sdk/fx/sound_layers.gd`, which layers the
  game's own recordings: one wrong path silences the whole gun, so check the extension (`mp_dry fire*` are .wav, most others .ogg).
  Guns in the showcase extend `tools/showcase_exhibit.gd`.
- **Last Call in a gamemode:** `<mode>/{adapter,referee,rulebook}.gd` extend the ones in `bar/` (what's the same at any gun table: our
  drinks, item rules, last charges, winning a round), which extend Last Call's own. Presets are built from `common()`, `eased()` and
  `pushed()` in `bar_rulebook.gd`. In Russian Roulette a load costs one charge, so anything that gives one back must be rare or a
  round never ends: `supply` in `needs()` is how many of an item the briefcase holds per round (host: `gun_mode.is_out_of()`).
  `modes/russian_roulette/odds.gd` is its tracker. Every screen works out the pot itself (`pot.gd`), from the same events as the referee.
  A client starts in the first gamemode and changes over when the host says so (`-Flags late-mode=russian_roulette` does that in a
  bot match), so what a mutation puts into the game must go in once per match (`ItemInstaller.of(session)`).
- **The game's turn clock never runs** (`GlobalVariables.timeouts_enabled` is false and nothing sets it): no rules about running out of time.
- **Items** (`mutations/last_call/bar/`): catalog in `items.gd` (ids: Moonshine 7, reusing the unused medicine slot;
  Liquid Courage 11; Round on the House 12). `drink_item.gd` builds any drinkable item
  from the beer (`SPECS`: model, liquid colours); new ids need `Items.SLOTS` raised, which the
  game-state hook uses to widen `global_item_count_on_table_by_id` (the game's only fixed
  11-entry per-id array); the installer appends the item resource and resizes the player arrays.
  Use animations are runtime copies of the beer's ("use item id N first/third person");
  first-person props are lit only by `light_mask backlight_beer`, so keep it on while visible.
  The host stamps hidden outcomes on the game's own packets in the packet-manager hook
  (`send_p2p_packet` and `PipeData` share the same dict): the Moonshine roll on "interact with
  item", Liquid Courage's save on "shoot user" (`courage.gd`; damage 0 in `before_shot`).
  Effects run in `bar_adapter.gd`'s `play_item` on every machine. New item: catalog entry, `SPECS`,
  a model and sounds in assets/src, a rule, the effect, the referee, tests, docs.
- **Liquids:** `sdk/fx/liquid.gd` + `liquid_math.gd` (unit-tested). Tune look and feel in
  `./tools/liquid-lab.ps1`, which copies the game's grading: ACES clipped at white 1.0,
  brightness 1.49, contrast 0.85, **saturation 0.3**, no ambient light, 8-level posterize (read
  with `--blackout-dump-env`). Colours that look right in Blender wash out to white in game;
  keep liquid albedo dark and saturated, and emission tiny. The lab is brighter than the table
  in game: Moonshine at (0.85, 0.5, 0.12) looked amber in the lab and milky white in game, so
  judge colours in game with `-Flags liquid-swatches` (each jar gets one of
  `LIQUID_CANDIDATES`). `-Flags no-liquid` turns the shader off to compare performance.
  Pass `source_color` uniforms as `Color`, never `Vector3`: a Vector3 skips the sRGB-to-linear
  conversion and renders far too light (this was most of the milky-white Moonshine).
- **Pouring drinks out (X):** `sdk/gun/discard.gd` (which items: an adapter's `discardable()`). The client marks the game's "interact with item
  request", the host marks its answer (`GunMode.begin_request`/`stamp`), and the item hook then
  skips the effect and points `active_id` at 100 + id for the animation (`bar/pour_anim.gd`,
  built from the use animation; sounds `<model>_pour.wav`). Any new drink belongs in `POURABLE`
  and needs `pour`/`neck` in `SPECS`. Test with `-Flags pour -Screenshots 1` (your seat goes first
  and presses X).
- **Balance:** a drink is 12 sips. Per player per round at 4 players and 3 charges, Standard
  averages 1 to 1.5 drinks plus a shot for dying, Casual up to 1 (Russian Roulette: at its 2 charges). After changing what a rule costs
  or adding one, run `./tools/balance.ps1` (`-Mode russian_roulette`) and update the table in docs/rules.md. A new gamemode needs a
  table in `tools/balance/`: it also shows how long a round is with players who use items well, which bots don't.
- **Rules menu (F1):** `ui/rules_menu.gd` on `ui/terminal.gd` (the look), with Last Call's page in
  `last_call/rules_page.gd`. In the lobby it edits `settings` (saved as
  overrides on the preset via the rulebook's `overrides_between`); in a match it shows the host's rules,
  from its `state`. New rules: add to `ORDER`, `INFO`, `standard()` in `last_call/<mode>/rulebook.gd` (or `COMMON` and `common()` in `bar/`), the referee, a test,
  and docs/rules.md; the menu picks them up. `-Flags rules-menu` screenshots the lobby
  and both views. The way in from the lobby is `ui/lobby_row.gd`, a row inside the game's own menu so its CRT effect covers it.
  It's drawn as one more screen of the lobby's terminal (copy CUSTOMIZE MATCH SETTINGS: green, outlined boxes, no
  scrolling; drink calls come in pages). In the lobby it sits on canvas layer 1, under the game's `vhs` layers so their effect
  covers it, and hides the game's menu while open; on layer 0 the lobby gets the clicks. In a match it's on layer 95.
- **Hands:** every item borrows the beer's "cylinder" hand pose, whose beer mesh is visible by
  default (the game never hides it). The installer hides it, or the item shows as a beer.
- **Assets:** `./tools/build-assets.ps1` (Blender 5.x headless + Pillow; `-Only courage`).
  `./tools/showcase.ps1` shows every item in a window with the game's grading (`-Shots`: stills
  to .tools/showcase); new items in `Items.ORDER` and `SPECS` appear there automatically.
  The model's origin doesn't matter: the installer aligns copies to the beer can's mesh (bottom
  on the table, centre in hand, rim at the lips). Size does: the can is about 1.2 wide, 1.9 tall.
  Objects named `table`/`hand` and empties `spot*` let one model stand on the table as one thing
  (the tray) and be drunk as another (a glass); see drink_item.gd.
- **Sounds:** `assets/src/item_sounds.py` (plain Python, `build-assets.ps1 -SoundsOnly`) writes
  `mod/assets/<model>_{pick_up,place_down,use_fp,use_tp}.wav`, synthesised, never the game's.
  Its times mirror `FP_LID`/`TP_LID`/`*_DRAIN`/`TP_DROP` in drink_item.gd: keep them in step.
  Ours are `AudioStreamWAV`; the beer's is an Ogg (fallback, cut before its shotgun rack).
- **Without touching the user's install:** `-Sandbox <name>` on launch.ps1. It runs on a hidden Windows desktop
  (`Start-Unseen` in tools/common.ps1): test games must never show up on the user's screen or take focus. `./tools/pace.ps1` plays a whole match with each mix
  of mutations; `./tools/gun-shots.ps1` photographs the double barrel from your seat.
- **Verify changes:** `./tools/test.ps1` (unit), then
  `./tools/launch.ps1 -Sandbox test -Bots -Autoplay -Rounds 1 -Speed 4 -Quit -Wait` (whole match, ~2 min,
  prints the mod log and any script errors). Add `-Screenshots 8` to see the HUD
  (`.tools/sandbox/test/appdata/Godot/app_userdata/Buckshot Roulette/screenshots`). The game renders at 960x540.
  `-NewItems` fills the briefcase with our items only and screenshots each drink (and table loads).
  Bot timing isn't deterministic even with `-Seed`.
- Rules, odds and protocol (referee, rulebook, trackers, barrels, courage, moonshine, discard, roster) stay free of game nodes so
  they remain unit-testable.
