# Host settings

The host's rules live in `%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.json`
(created on first launch):

```json
{
  "preset": "standard",
  "brave_blank_threshold": 0.5,
  "items": "auto",
  "rules": {
    "flatline": { "kind": "chug" },
    "last_rites": { "enabled": true, "count": 2 }
  }
}
```

`preset` is `casual`, `standard`, `degenerate` or `sober`. `rules` overrides single rules:
`enabled`, `kind` (`sip`, `shot`, `chug`, `finish`, `water`) and `count`. Rule ids are in
[rules.md](rules.md).

`items` is `auto` (Moonshine only when every player has the same mod version), `off`, or `on`
(always, even if someone seems to be missing the mod: their game will break when someone drinks).

## Game folder

`tools/install.ps1` finds the game in your Steam libraries. If it's somewhere else, set
`BUCKSHOT_GAME_DIR` or create `local.json` next to this repo's README with
`{"gameDir": "D:/path/to/Buckshot Roulette_windows"}`.
