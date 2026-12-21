# Blackout Roulette: notes for agents

Drinking-game mod ("Last Call" mode) for Buckshot Roulette multiplayer. Read README.md and docs/development.md first.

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
- **Authority:** only the host referees (`table.is_host()`); clients display what the host sends
  (packet category `BlackoutRoulette`, aliases `hello`, `call`, `items`). Clients send `ack`
  (version, steam id) to the host; the host turns items on via `core/lobby.gd`. Bot mode is host
  + no network, items on.
- **Items:** the game's per-id arrays have 11 entries (ids 0-10); new items must reuse a slot.
  Moonshine is slot 7 (`core/moonshine.gd`, `game/items/moonshine_item.gd`). Its use animations
  are runtime copies of the beer's ("use item id 7 first/third person"); first-person props are
  lit only by `light_mask backlight_beer`, so keep it on while the prop is visible.
  The host stamps the roll on the game's "interact with item" packet in the packet-manager hook
  (`send_p2p_packet` and `PipeData` share the same dict).
- **Liquids:** `game/fx/liquid.gd` + `core/liquid_math.gd` (unit-tested). Tune look and feel in
  `./tools/liquid-lab.ps1`, which copies the game's grading: ACES clipped at white 1.0,
  brightness 1.49, contrast 0.85, **saturation 0.3**, no ambient light, 8-level posterize (read
  with `--blackout-dump-env`). Colours that look right in Blender wash out to white in game;
  keep liquid albedo dark and saturated, and emission tiny. The lab is brighter than the table
  in game: Moonshine at (0.85, 0.5, 0.12) looked amber in the lab and milky white in game, so
  judge colours in game with `-Flags liquid-swatches` (each jar gets one of
  `LIQUID_CANDIDATES`). `-Flags no-liquid` turns the shader off to compare performance.
  Pass `source_color` uniforms as `Color`, never `Vector3`: a Vector3 skips the sRGB-to-linear
  conversion and renders far too light (this was most of the milky-white Moonshine).
- **Rules menu (F1):** `game/rules_menu.gd`. Outside a match it edits `settings` (saved as
  overrides on the preset via `Rules.overrides_between`); in a match it shows the host's rules,
  sent in `hello`. New rules: add to `Rules.ORDER`, `INFO`, `standard()`, the referee, a test,
  and docs/rules.md; the menu picks them up. `-Flags rules-menu` screenshots both views.
- **Hands:** the jar borrows the beer's "cylinder" hand pose, whose beer mesh is visible by
  default (the game never hides it). The installer hides it, or the jar shows as a beer.
- **Assets:** `./tools/build-assets.ps1` (Blender 5.x headless + Pillow without `python -I`).
  The model's origin and size don't matter much: the installer aligns copies of the jar to the
  beer can's mesh (bottom on the table, centre in hand, rim at the lips).
- **Verify changes:** `./tools/test.ps1` (unit), then
  `./tools/launch.ps1 -Install -Bots -Autoplay -Rounds 1 -Quit -Wait` (whole match, ~8 min,
  prints the mod log and any script errors). Add `-Screenshots 8` to see the HUD
  (`%APPDATA%\Godot\app_userdata\Buckshot Roulette\screenshots`). The game renders at 960x540.
  `-Moonshine` fills the briefcase with Moonshine and screenshots each drink (and table loads).
  Bot timing isn't deterministic even with `-Seed`.
- `mod/core/` stays free of game nodes so it remains unit-testable.
