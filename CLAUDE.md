# Blackout Roulette: notes for agents

Buckshot Roulette multiplayer mod: gamemodes the host picks (Buckshot, Russian Roulette, Liar's Dice, Liar's Deck) and "mutations" switched on
on top: Last Call (the drinking game, in all of them) and Double Barrel (Buckshot only). Read README.md, docs/development.md and docs/sdk.md (the architecture) first.

- **Target:** game v2.2.0.6 (`GlobalVariables.currentVersion_nr` + hotfix), Godot **4.1.1**.
  Scripts must parse on 4.1.1: no `type_string`, no 4.2+ APIs. `tools/test.ps1` runs on 4.1.1.
- **Game source for reference:** `E:\Projects\_buckshot-reference\v2.2.0.6\raw` (plain .gd,
  dumped by `_buckshot-reference/tools/pck_extract.py`). Never copy game files into this repo.
- **Loading:** `override.cfg` autoload → `mod/blackout_roulette.gd`, which `take_over_path`s
  the game scripts listed in `HOOKS`. Hooks must match the original method signatures exactly
  and `await super()` when the original is a coroutine. Godot 4 doesn't call a parent's
  `_ready` implicitly, so don't override `_ready` in hooks.
- **Typing:** game nodes are untyped variables (`var p = ...`); calling game methods on a
  `Node`-typed variable fails to parse. Mod scripts are typed with the preloaded consts. A const named like one of the game's own classes
  (`Board`) loses to it as a type, in the real game only: `tests/test_sdk.gd` keeps the list. A lambda that only calls a static function of its
  own script has no `self` in 4.1: make that function an ordinary one.
- **Architecture:** `sdk/` (the kit) ← `modes/<mode>/` (gamemodes) and `mutations/<mutation>/` (with one adapter per
  gamemode in `<mode>/adapter.gd`), listed in `catalog.gd`. Never branch on a mode or mutation id: what differs goes in an
  adapter, and mutations learn about each other only through what `annotate()` adds to events. `sdk/` and `ui/` name no mode or
  mutation (`tests/test_sdk.gd` checks). Hooks stay a few lines: report to the gamemode, apply its answer.
- **Authority:** only the host decides (`session.is_host()`); clients show what it sends (packet category `BlackoutRoulette`:
  `ack` client to host; `state` and `mutation` host to all; `gamemode` host to all or one, `ask` player to host; `sdk/session.gd`). A build is the version plus a hash of the mod's
  files (`sdk/build.gd`), so any two different builds keep off what everyone needs, even with the same VERSION. `state` carries the host's build. Bot mode is
  host + no network, so packets are covered only by `tests/test_network.gd`: extend it when they change.
- **Heads** (`sdk/heads.gd`): everyone's mask turns with their camera, in every gamemode. Not through the packets above: the game reads
  one a frame from channel 0, so looks have Steam channel 7 (unreliable, host relays, same build only: `session.same_mod()`). Bots:
  `autoplay.gd` calls `heads.put()`. Tests give it a `wire` of their own (`tests/test_heads.gd`); real Steam only in an online match.
- **Screens over a match** (CanvasLayers) join the group `Hud.SCREENS`: `session.gd` sets their `visible` every frame, off under the game's
  Esc menu, so use a node inside for your own hiding. `-Flags menu=20` takes pictures of it.
- **What it looks like** (`sdk/hud.gd`, `sdk/choice.gd`): the game's own way, bare white words in its font with a black edge, brackets around what
  you point at, no boxes. What everyone has to keep in mind goes in the top left corner, your move at the bottom, whatever belongs to a player in the
  world (their name tag, the table). Bottom left is Last Call's: its calls are printed there (`last_call/receipt.gd` on `paper.gd`; the tab too), and
  the pot is a glass by your left hand (`pot_glass.gd`). Notes keep `Hud.SIDES` clear for that.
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
  Its gun is `sdk/gun/revolver/`. Test: `-Flags "mode=russian_roulette,mutations=none"`; put `gun,` in front for pictures (a bare word after `mutations=` counts as one), but that deals
  only shotgun tools, so no items turn up.
- **Its items** (`modes/russian_roulette/items/`, ids 13 to 17: Gun Oil, Loose Round, Bad Penny, Dentist's Mirror, Toe Tag): each is an act (`sdk/fx/act.gd`: model, moves,
  sounds), played the same by the preview app and by `sdk/gun/items/stage.gd` in the game, which borrows the revolver (`looks.lend()`), brings its
  own light in first person (the game has none there: `OURS` is a render layer) and its own camera places. The host's flip for the penny travels
  as `PENNY_KEY` on "interact with item". `cylinder.gd` and `odds.gd` must agree on what an item does. In an act don't tween
  "transform" (4.1 gets the scale wrong), and `gun.turn` ends differently on every machine: never read what's on top from it.
  The game's item packet has the chamber in it: `_stamp_item()` empties that (`HUSHED_KEY`), and only whoever holds the mirror is told.
  **Never let another machine know what someone saw** (theirs shows dull glass).
  The tag asks who it's for: `sdk/gun/items/picker.gd` borrows the game's own picking of a target, `pick_stage.gd` waits for the host's `tag`,
  `mode.gd`'s `next_up()` has the answer. In an autoplay match your seat really clicks (`FAILED: clicking` in the log if it did nothing).
  `grip()` in an act is fitted to one of the game's hand poses, like `LIES`: refit if the model changes. `-Flags shots=grab` for pictures.
- **Liar's Dice** (`modes/liars_dice/`): to the game a hand is a load of one live. `mode.gd`'s `deal()` plays the hand instead of showing shells, then the host
  sends the game's own "pickup shotgun" and "shoot user" for the loser: charges, dying and winning stay the game's, and its next "load" is the next hand,
  or the next one to pay: a right Spot On makes everyone else lose (`_payer`, `_payers`, and `_unpaid` on every machine). The loser opens (`round.gd`).
  The gun is the revolver: the shotgun sweeps 7 units around the middle, sawed off too, and the cups start at 3.3 (unit-tested, like `PEEK_ANGLE`: every die shows).
  `rules/` is pure: `round.gd` is the host's and has all the dice, `seen.gd` is what one player knows. **Never send anyone else's dice before the call.**
  `table/cups.gd` (cups, cameras, a queue of moves; seat space, player at +X, ring at 0.49), `hands.gd` (the others' hands on their cups: the
  game has a hand per pose, side by side; `LIES` is fitted to the pose and the cup, so refit if either changes), `cup.gd`, `die.gd`;
  `ui/screen.gd` (your dice, dark unless you hold E to peek; the bid, the buttons). `MAIN_shotgun_loading_in_progress` stays true during a hand, or the game passes the gun on when someone
  leaves. `docs/liars-dice.md` has the rules and what's undecided; `tools/liars_dice_sim.gd` its numbers; `tests/test_dice_match.gd` plays it
  on two machines. Pictures: `-Flags "mode=liars_dice,shots=dice_"` with `-Screenshots 3`; your seat's bot clicks the real buttons and logs `FAILED: clicking` if that did nothing. `me-liar=1`: your seat calls every bid.
  `spot-on=1`: every hand is a right Spot On.
  What's the same in Liar's Deck is in `sdk/gun/hand_mode.gd`, `hand_screen.gd` and `tabletop.gd` (the queue of moves).
  The gun comes to whoever pays over the cups (`held.gd`'s `OVER`, unit-tested).
  **Its items** (`items/`, ids 18 to 20: Peephole, Rabbit's Foot, Pliers) are the game's kind, like everyone's: the briefcase, the places on the table, its cursor. To the
  game it's the turn of whoever's turn it is here (`_pass_turn()`), items on and the gun off (`_point()`; `_mind_your_turn()` settles it every frame), and no item ends it.
  `use_item()` asks whose cup (`picker.gd`) or uses it right away: `item_round.gd`'s `use()` says what comes of it, a `dice_item` event, with what someone finds out in its
  `secret`, to them alone (`_tell_events()`); a crushed die's number only to whose it was. `cups.gd`'s `_use()` plays the act at the cup, with your camera or, for the others,
  `_watch()`'s, to the left of whoever does it (there you see what's in their right hand), and then `_put_down()` lets the game go on. `hands.gd`'s `HOLDS` is fitted to each
  act's model. Mutations hear the usual `on_item()`, and `on_dice_item()` once it's known whose cup. A charge an item gives back gets to the dealer with `put_right()`.
  No briefcase while someone still has to pay (`deals_now()`). Flags: `new-items=pliers`, pictures `dice_item`, `own_item`, `pick`. `tools/liars_dice_items_sim.gd` has what
  they do to a round.
  A host's own move goes through in the same frame, a client's doesn't.
- **Liar's Deck** (`modes/liars_deck/`): same bones as Liar's Dice, but no shot is the game's: everyone has a revolver (`looks.each_their_own`,
  `revolver/own.gd`) and `sdk/gun/volley.gd` does what the game's shot does, for several at once, on every machine. The game only hears "end turn"
  (`UserEndTurn_Packet`) with the winner, -1 for not yet or `NOBODY` (-2); then it asks for the next load, which is the next hand.
  `rules/round.gd` is the host's (`hand.gd` has the cards, `guns.gd` where each live is); **a play's event has how many and from which places in the hand,
  never what, and "aimed" never at whom.** The host waits as long as `table/felt.gd` takes (`seconds_of_call`, `seconds_of_shots`): change a step, change
  those. `fan.gd` (someone's cards; `palm` is what they're held by: yours hangs from the camera, theirs from `grip.gd`'s hand), `deck.gd` (the deck
  and the pile on it: only the last play stays in front of someone, and on a call every hand goes there, so what's turned over has the room),
  `tally.gd` (clicks, "2/6": on the game's name tags, yours on the table). `ui/table_corner.gd`: whose table it is and the last claim (`felt.gd` says when, with `asked`). Keep it narrow, `Hud.CARDS_FROM` is where the middle of the screen starts.
  Tests: `tests/test_liars_deck.gd` (rules), `test_deck_match.gd` (two machines; stand-ins shared in `hand_match.gd`), `test_volley.gd`, `test_deck_table.gd`.
  Pictures: `-Flags "mode=liars_deck,shots=deck_" -Screenshots 3`, with `rig=chaos` or `master` (`many=3`), `live=1`, `ring=1` (with those: nobody left), `clicks=3`.
  `docs/liars-deck.md` has the rules, `tools/liars_deck_sim.gd` its numbers.
- **What players say** (`sdk/voice.gd`): in the singleplayer dealer's box, one pitch per seat. The game shakes the node it's in every frame, so
  `lift` moves what's inside. `shots=says` takes pictures of it.
- **Revolver** (`sdk/gun/revolver/`, for all but Buckshot): `looks.gd` takes the shotgun off every render layer (the game still shows and
  hides it; `layers_of()` has the ones it had) and hangs revolvers from it: `held.gd` per player, `table_gun.gd` for the one on the table and its load.
  While lying there the shotgun's own space has -X up, and it turns to face each player.
  Plate top is world Y 0.49: for the load the gun is held `NEARER` the camera and smaller, which looks the same but clears the table and
  the tray's box. The clamps are hidden, the pointer's collider is resized (`table_gun.gd`). The game's hand is shaped for the thin fore-end, so other players'
  guns get a `slimmed` grip and their index finger is moved `on_trigger` (`held.gd`). `revolver.gd` (parts, moves), `revolver_sounds.gd`. Muzzle -Z, up +Y; each part's origin is its pivot. Its texture is
  baked in Blender (`assets/src/revolver_model.py`). Both guns share `sdk/fx/model.gd` and `sdk/fx/sound_layers.gd`, which layers the
  game's own recordings: one wrong path silences the whole gun, so check the extension (`mp_dry fire*` are .wav, most others .ogg).
  Guns in the showcase extend `tools/showcase_exhibit.gd`.
- **Last Call in a gamemode:** `<mode>/{adapter,referee,rulebook}.gd` extend the ones in `bar/` (what's the same at any gun table: our
  drinks, item rules), which extend Last Call's own (last charges, winning a round); without items extend those directly, as Liar's Deck does.
  Presets are built from `common()`, `eased()` and `pushed()` in `rulebook.gd` and `bar_rulebook.gd`. In Russian Roulette a load costs one charge, so anything that gives one back must be rare or a
  round never ends: `supply` in `needs()` is how many of an item the briefcase holds per round (host: `gun_mode.is_out_of()`).
  `modes/russian_roulette/odds.gd` is its tracker. Every screen works out the pot itself (`last_call/pot.gd`, shared, and one per mode), from the same events as the referee.
  A client starts in the first gamemode and changes over when the host says so (`-Flags late-mode=russian_roulette` does that in a
  bot match), so what a mutation puts into the game must go in once per match (`ItemInstaller.of(session)`).
- **The game's turn clock never runs** (`GlobalVariables.timeouts_enabled` is false and nothing sets it): no rules about running out of time.
- **Items** (`mutations/last_call/bar/`): catalog in `items.gd` (ids: Moonshine 7, reusing the unused medicine slot;
  Liquid Courage 11; Round on the House 12). `drink_item.gd` builds any drinkable item
  from the beer (`SPECS`: model, liquid colours). Putting items into the game is shared (`sdk/gun/items/`): `new_items()` of every
  gamemode and mutation, one installer. The game-state hook widens `global_item_count_on_table_by_id` (the game's only fixed
  11-entry per-id array) by `item_slots()`; the installer appends the item resources and resizes the player arrays. No gaps in the ids.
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
- **Balance:** a drink is 12 sips. Per player per **game** (three rounds, 4 players, recommended settings), Standard averages 1 to 1.5
  drinks and about one shot, Casual about 1 and no shots, Degenerate 3 to 5 and a few shots. (Up to 0.6 that was per round: three times too much.)
  So dying costs a shot only in the last round (`last_orders`), a pot fills by one for `every` so many, and a new rule is off in Standard
  unless something else goes down for it. `tools/replay_log.gd` says what a real match's log would cost now: trust it over the simulation.
  Referee tests have prices of their own (`tests/house_rules.gd`), so rebalancing doesn't touch them. After changing what a rule costs
  or adding one, run `./tools/balance.ps1` (`-Mode russian_roulette`, `-Mode liars_dice`, `-Mode liars_deck`) and update the table in docs/rules.md. A new gamemode needs a
  table in `tools/balance/`: it also shows how long a round is with players who use items well, which bots don't.
- **Recommended match settings:** `needs(players)` of the gamemode, then of its mutations (later ones win: `sdk/match_settings.gd`). In the lobby
  `ui/lobby_settings.gd` puts them into the game's own match customization, where the host sees and changes them; `mode.tune()` only fills in
  what's random when there was no lobby (bots). Every gamemode needs `charges` and `items`: the host's leftovers would spoil it otherwise.
- **Order of events:** what a mutation hears about a hand goes through the table's queue (`_felt.then`), all of it or none: the host's clock doesn't
  wait for a table that's behind (in 0.6 the shots came before the call, and the pot was gone).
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
- **Verify changes:** `./tools/test.ps1` (unit; `run_tests.gd -- --part=1/4` runs a quarter, for four at the same time), then
  `./tools/launch.ps1 -Sandbox test -Bots -Autoplay -Rounds 1 -Speed 4 -Quit -Wait` (whole match, ~2 min,
  prints the mod log and any script errors). Add `-Screenshots 8` to see the HUD
  (`.tools/sandbox/test/appdata/Godot/app_userdata/Buckshot Roulette/screenshots`). The game renders at 960x540.
  `-NewItems` fills the briefcase with our items only and screenshots each use (and table loads). `-Flags "me-first=1,new-items=bad_penny"`: only
  that one, and your seat starts. `-Speed` over 1 throws the pictures' timing off.
  Bot timing isn't deterministic even with `-Seed`.
- Rules, odds and protocol (referee, rulebook, trackers, barrels, courage, moonshine, discard, roster) stay free of game nodes so
  they remain unit-testable.
