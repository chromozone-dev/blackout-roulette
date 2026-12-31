# Host settings

Press **F1** in the multiplayer lobby to pick the [gamemode](gamemodes.md), switch [mutations](mutations.md) on or off and change your rules: the preset,
the new items, the Brave Blank odds, and every rule's drink. Changes save as you go and apply to
the matches you host. In a match, F1 shows the host's rules for that match, read-only.

The menu writes the file below, which you can also edit by hand.

The host's rules live in `%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.json`
(created on first launch):

```json
{
  "mode": "buckshot",
  "mutations": ["last_call", "double_barrel"],
  "recommended_settings": true,
  "items": "auto",
  "last_call": {
    "preset": "standard",
    "disabled_items": ["round_on_the_house"],
    "buckshot": {
      "brave_blank_threshold": 0.5,
      "rules": {
        "flatline": { "kind": "chug" },
        "last_rites": { "enabled": true, "count": 2 }
      }
    },
    "russian_roulette": {
      "brave_blank_threshold": 0.33,
      "rules": { "the_pot": { "count": 2 } }
    }
  }
}
```

`mode` is `buckshot`, `russian_roulette`, `liars_dice` or `liars_deck`. `mutations` lists the ones that are on (`[]` for none). `recommended_settings` sets the
match up the way that suits them: [below](#recommended-match-settings).

A mutation's own settings are under its name, and what only applies to one gamemode is under that
(`buckshot`, `russian_roulette`, `liars_dice`, `liars_deck`). Files from 0.5 and older, with everything at the top, still work: they're rewritten the
next time you change something.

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

## Recommended match settings

Every gamemode, and Double Barrel, comes with the charges and items that suit it. While you're the host in the lobby, they're put into
the game's own **CUSTOMIZE MATCH SETTINGS**, for all three rounds, and everyone sees that the match is customized. F1 says which they are.

| | Charges | Items a load |
|---|---|---|
| Buckshot Roulette | 3 | 2 |
| with Double Barrel | 2 | 2, 0, 2, 0, and no burner phone |
| Russian Roulette | 2 | 2, 1, 1, 1 |
| Liar's Dice | 2 with four players, 3 with three, 4 with two | 1, 0, 0, 0 |
| Liar's Deck | 1 | none |

Items are for the game's four loads, which repeat. The first load of a round uses the first number too.

- **Want something else?** Change it in CUSTOMIZE MATCH SETTINGS afterwards. Yours count until you pick another gamemode or mutation.
- **Switched off** (in F1), your match settings are what they were before.
- Items that make no sense in a gamemode stay out either way.
