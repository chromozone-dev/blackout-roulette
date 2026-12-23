# Gamemodes, mutations and adapters

How the mod is put together, and how to add to it.

- A **gamemode** is the game being played at the table. One per match. Today: Buckshot Roulette, Russian Roulette.
- A **mutation** is something the host switches on top of it. Any mix. Today: Last Call, Double Barrel.
- An **adapter** is what one mutation does in one gamemode. A mutation has one for each gamemode it
  supports, in its own folder. Where there's no adapter, the mutation isn't offered.

```
mod/
  blackout_roulette.gd      autoload: puts the hooks in, makes a session for each match
  catalog.gd                the list of gamemodes and mutations: the only place that names them all
  settings.gd               the host's choices, saved
  sdk/                      the kit. Knows no gamemode or mutation by name (a test checks)
    session.gd              one match: who's here, what's in play, packets
    gamemode.gd  mutation.gd  adapter.gd     what you extend
    roster.gd  build.gd     who has the same build
    table.gd                the game's node layout, and the only file that knows it
    hud.gd                  cards, notes, the hint
    gun/                    for games played with the gun: gun_mode.gd (events), gun_adapter.gd,
                            shell_tracker.gd (the odds), discard.gd (getting rid of an item)
    hooks/                  the game scripts we stand in for: they report and obey, nothing more
    fx/                     sloshing liquid, loading models and .wav files, layered sounds, poses,
                            animations of a player's own
  modes/<gamemode>/mode.gd  its rules, with its helpers next to it
    gun/                    how its gun looks and sounds (Russian Roulette)
  mutations/<mutation>/
    <mutation>.gd           what's the same in every gamemode
    <gamemode>/adapter.gd   what it does in that one, with its helpers next to it
    <anything else>/        parts its adapters share (Last Call's bar/, Double Barrel's gun/)
  ui/                       the F1 screen and its row in the lobby
  dev/                      bot matches, autoplay, screenshots
```

## What happens in a match

1. The match scene loads. The autoload makes a `Session` with the gamemode and every mutation that
   has an adapter for it, in play or not (the game needs to know about new items this early).
2. Players tell the host what they have (`ack`). The host works out what can be in play and tells
   everyone (`state`), again after every change.
3. Before the first round is rolled the host waits up to 8 seconds for anyone it needs, then
   settles: what's in play is final. A gamemode that needs everyone gives way to the first in the catalog
   if someone lacks the mod. `needs()` fills in match settings left on random.
4. The hooks report to the gamemode. It turns that into an event and passes it to the adapters in
   play, in catalog order. This runs on every machine; only the host decides anything.
5. The scene goes, and the session with it. Nothing carries over.

For a shot, for example: every adapter's `annotate()` adds what it reads off the packet, then every
`before_shot()` may change `shot.damage`, then the game does the damage, then every `on_shot()`
hears the result.

## Rules

- **No `if mode == ...` or `if mutation == ...`.** What differs per gamemode goes in an adapter. A
  mutation that needs to know about another reads what it added to the event (Last Call's Both
  Barrels rule reads `event.both`), and works when it isn't there.
- **The host decides, everyone applies.** Anything random or hidden: roll it on the host in
  `stamp()`, onto the packet the game is sending anyway, and act on it in `annotate()` or
  `play_item()` on every machine. For anything else use `session.send()` and the mutation's
  `receive()`.
- **Mix in any order.** Multiply damage or set it to 0; don't assume you're first.
- Keep rules and odds in files without game nodes, so they can be tested (`tests/`).

## Adding a mutation

1. `mutations/<id>/<id>.gd` extends `sdk/mutation.gd`, with `INFO` and `ADAPTERS`.
2. `mutations/<id>/<gamemode>/adapter.gd` extends `sdk/gun/gun_adapter.gd` (or `sdk/adapter.gd` for
   a game without the gun). Override what you need; the base files list everything there is.
3. A line in `catalog.gd`. The F1 screen, the settings file and the network pick it up.
4. If it has something to set: an `OPTIONS` script (`read(data)`, `write()`), and a page for F1
   (`menu_page()`, see `ui/rules_menu.gd`). Last Call has both.

## Adding a gamemode

1. `modes/<id>/mode.gd` extends `sdk/gun/gun_mode.gd` (or `sdk/gamemode.gd`), with `INFO`. It can
   change whatever it inherits; `super()` passes things on to the mutations.
2. A line in `catalog.gd`: the F1 screen offers it, and the host's choice reaches everyone.
3. An adapter in each mutation that should work with it, and an entry in its `ADAPTERS`. For Last
   Call also a referee and a rulebook, listed in `BOOKS` in `options.gd`; the tab, cards, presets and menu
   page are shared already. If there's a gun, extend the ones in `bar/`: the drinks come along, and so do
   the rules that are the same whatever gun it is. A file in `tools/balance/` tells you how much people drink.

Check that a round ends. `supply` in `needs()` limits how many of an item the briefcase holds each round:
Russian Roulette needs it for everything that gives a charge back.

`modes/russian_roulette/` is the example of one that changes the game: `shape_load()` decides what's
loaded, `targets()` who may be shot, `turn_over()` whose turn is next and when to load, `enter()` and
`leave()` put its gun in and take it out. `INFO.everyone` keeps it off unless all players have the mod.
