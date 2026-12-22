# Host settings

Press **F1** in the multiplayer lobby to change your rules: the preset,
the new items, the Brave Blank odds, and every rule's drink. Changes save as you go and apply to
the matches you host. In a match, F1 shows the host's rules for that match, read-only.

The menu writes the file below, which you can also edit by hand.

The host's rules live in `%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.json`
(created on first launch):

```json
{
  "preset": "standard",
  "brave_blank_threshold": 0.5,
  "items": "auto",
  "disabled_items": ["round_on_the_house"],
  "rules": {
    "flatline": { "kind": "chug" },
    "last_rites": { "enabled": true, "count": 2 }
  }
}
```

`preset` is `casual`, `standard`, `degenerate` or `sober`. `rules` overrides single rules:
`enabled`, `kind` (`sip`, `shot`, `chug`, `finish`, `water`) and `count`. Rule ids are in
[rules.md](rules.md).

`items` is `auto` (new items only when every player installed the same build of the mod), `off`, or `on`
(always, even if someone seems to be missing the mod: their game will break when someone uses
one). `disabled_items` leaves single items out of the briefcase: `moonshine`, `liquid_courage`,
`round_on_the_house`.

## Game folder

`Install.cmd` finds the game in your Steam libraries, and asks for the folder with
`Buckshot Roulette.exe` if it can't. You can also set `BUCKSHOT_GAME_DIR`. From the repo,
`tools/install.ps1` also reads `local.json` next to the README:
`{"gameDir": "D:/path/to/Buckshot Roulette_windows"}`.
