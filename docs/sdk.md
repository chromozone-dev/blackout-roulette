# Gamemodes, mutations and adapters

How the mod is put together, and how to add to it.

- A **gamemode** is the game being played at the table. One per match. Today: Buckshot Roulette, Russian Roulette,
  Liar's Dice, Liar's Deck.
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
    heads.gd                everyone's head turns with their camera
    hud.gd                  words on screen (the match's name, notes, the hint) and what they look like; choice.gd: one you can click
    voice.gd                what players say, in the box the singleplayer dealer talks in
    gun/                    for games played with the gun: gun_mode.gd (events), gun_adapter.gd,
                            shell_tracker.gd (the odds), discard.gd (getting rid of an item)
                            volley.gd: several guns going off at once
                            hand_mode.gd, hand_screen.gd, tabletop.gd: a game of hands (dice, cards) with
                            the gun for whoever loses: packets and leaving, the screen, one move after another
      items/                putting new items into the game: installer.gd, new_item.gd (a model where the
                            game has its own), act_item.gd and stage.gd (one that's used with its act)
      revolver/             the revolver in the shotgun's place, for any gamemode: looks.gd is all you talk to.
                            own.gd is a player's own one (looks.each_their_own)
    hooks/                  the game scripts we stand in for: they report and obey, nothing more
    fx/                     sloshing liquid, loading models and .wav files, layered sounds, poses,
                            animations of a player's own, act.gd (an item's model, moves and sounds)
  modes/<gamemode>/mode.gd  its rules, with its helpers next to it
    items/                  its own items: catalog.gd, and an act for each
    rules/ table/ ui/       Liar's Dice and Liar's Deck: the rules, what's on the table, your panel and buttons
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
   if someone lacks the mod. What `needs()` recommends has been in the lobby's match settings since the host picked it (`ui/lobby_settings.gd`,
   `sdk/match_settings.gd`); items it can't have go out now.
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
- **What's secret stays with the host.** Anything sent to everyone can be read by everyone. Send a player only what they may
  know (`session.tell(about, payload, socket)`), and check whatever they send back.
- **The host decides, everyone applies.** Anything random or hidden: roll it on the host in
  `stamp()`, onto the packet the game is sending anyway, and act on it in `annotate()` or
  `play_item()` on every machine. For anything else use `session.send()` and the mutation's
  `receive()`.
- **Nothing of ours over the game's menu (Esc).** Whatever draws over a match joins the group `Hud.SCREENS`, on its CanvasLayer:
  the session hides them all while `table.menu_open()`. So don't use the layer's own `visible` for anything else.
- **Mix in any order.** Multiply damage or set it to 0; don't assume you're first.
- Keep rules and odds in files without game nodes, so they can be tested (`tests/`).
- **Don't name a preloaded script like one of the game's classes** (`Board`, `Dialogue`). In the real game theirs wins wherever it's used as a
  type, and the script doesn't load. `tests/test_sdk.gd` has the list.

## Adding a mutation

1. `mutations/<id>/<id>.gd` extends `sdk/mutation.gd`, with `INFO` and `ADAPTERS`.
2. `mutations/<id>/<gamemode>/adapter.gd` extends `sdk/gun/gun_adapter.gd` (or `sdk/adapter.gd` for
   a game without the gun). Override what you need; the base files list everything there is.
3. A line in `catalog.gd`. The F1 screen, the settings file and the network pick it up.
4. If it has something to set: an `OPTIONS` script (`read(data)`, `write()`), and a page for F1
   (`menu_page()`, see `ui/rules_menu.gd`). Last Call has both.

## Adding an item

A gamemode or a mutation returns its items from `static func new_items()`: a list of specs, each with an `id`, `key`,
`name`, `description`, limits, and the `maker` that builds it. The installer (`sdk/gun/items/installer.gd`) puts all of
them into the game once per match, whatever is in play, on every machine. The game looks items up by their id, so there
can't be a gap in the ids: if one doesn't load, none go in. Who deals which is up to `on_roster()`.

- **A drink** is made by Last Call's `drink_item.gd`, which borrows the beer's animations: a line in `SPECS` and a model.
- **Anything else** gets an **act**: a script that extends `sdk/fx/act.gd`, with the model, the moves (`use(result)`) and the
  sounds. `act_item.gd` makes an item of it, and `stage.gd` plays it: in front of you with the gun, in someone's hands
  across the table, or on the table for everyone. `./tools/showcase.ps1 -Only <key>` plays the same act without the game: add
  it to `GUNS` in `tools/item_showcase.gd`. The game's light is different, so check it there too.
- **What it does** goes in the gamemode's `use_item()`, which runs on every machine. If chance has a say, the host rolls in
  `stamp()` and puts it on the packet, as Bad Penny does. If only one player may know, the host tells only them
  (`session.tell()`), as with the Dentist's Mirror. The game's own item packet says what's in the chamber: take that off
  (`_stamp_item()` in Russian Roulette).
- **Someone to pick:** give the spec `picks`, the line you see while you choose. Then `sdk/gun/items/pick_stage.gd` plays it: you
  choose with the game's own way of picking who to shoot (`picker.gd`), the host checks the answer in `pick()`, and only then does
  the act go on, on every machine. Whose turn is next is `next_up()`; `turn_started()` says it has begun.
- **An act of your own staging:** with `waits` in the spec the game holds on until you call the interaction's `EndItemInteraction()`. Liar's
  Dice plays its acts at somebody's cup that way (`cups.gd`).
- **In someone's hands** across the table the act runs too, with `theirs` true: from there it may need other places. In the hand from
  the briefcase to the table, `held()` is the model, `grip()` where it sits in that hand and `pinched()` whether it's between two fingers.
- Odds, autoplay (`dev/autoplay.gd`), `tools/balance/` and the docs want to know about it too.

`modes/russian_roulette/items/` has five to copy from, `modes/liars_dice/items/` three that need a cup.

## Adding a gamemode

1. `modes/<id>/mode.gd` extends `sdk/gun/gun_mode.gd` (or `sdk/gamemode.gd`), with `INFO`. It can
   change whatever it inherits; `super()` passes things on to the mutations.
2. A line in `catalog.gd`: the F1 screen offers it, and the host's choice reaches everyone.
3. An adapter in each mutation that should work with it, and an entry in its `ADAPTERS`. For Last
   Call also a referee and a rulebook, listed in `BOOKS` in `options.gd`; the tab, cards, presets and menu
   page are shared already. If items are dealt, extend the ones in `bar/`: the drinks come along, and so do
   the rules that are the same whatever gun it is. If not, extend Last Call's own, which have the rules about charges
   and rounds (Liar's Deck does). A file in `tools/balance/` tells you how much people drink.

Check that a round ends. `supply` in `needs()` limits how many of an item the briefcase holds each round:
Russian Roulette needs it for everything that gives a charge back.

`modes/russian_roulette/` is the example of one that changes the game: `shape_load()` decides what's
loaded, `targets()` who may be shot, `turn_over()` whose turn is next and when to load, `enter()` and
`leave()` put its gun in and take it out. `INFO.everyone` keeps it off unless all players have the mod.

`modes/liars_dice/` and `modes/liars_deck/` are examples of one with **turns of its own**, where the gun is only what losing costs.
Both extend `sdk/gun/hand_mode.gd`, which has what they share: the host's round and who hears what, someone leaving in the middle, and an
empty briefcase, unless your `needs()` has some `items`.

- `deal()` returns true: the game asked for a load, and this gamemode does something else with it. The game waits until a
  shot is fired, then asks for the next one.
- `aims()` returns false: nobody picks a target the game's way.
- **The shot, with the game's gun** (Liar's Dice): the host fires for the loser with the game's own packets, so the charge, the
  death and the winner are the game's business. If several have to pay, each load the game asks for is the next one's.
- **The shot, with their own** (Liar's Deck): `looks.each_their_own` gives everyone a revolver (`looks.own(socket)`). The game can only do one
  shot at a time, so `volley.gd` does what the game's shot does, for as many as there are, on every machine. The game only hears that the
  turn is over, and who has won.
- `_voice.say()` puts a line in the dealer's box. `_voice.lift` raises it above your own panel.
- **Items on turns of your own** (Liar's Dice): the game lets someone use an item if it's their turn, so tell it whose that is
  (`has_turn` and the game state's `MAIN_active_current_turn_socket`, `_pass_turn()` there), switch their items on and the gun off, and stamp
  `ending_turn_after_item_use` false. `deals_now()` says whether the briefcase comes before the next load.
- `session.ask()` takes a move to the host, which gets it in `asked()`. `session.tell()` takes what came of it to everyone or to one
  player, in `receive()`. What only one of them may know of an event goes in its `secret` (`hand_mode.gd`'s `_tell_events()`).
- Its events (`on_hand()`, `on_bid()` or `on_play()`, `on_dice_item()`, `on_call()`, `on_left()`) are in its own `adapter.gd`, which extends `gun_adapter.gd`.
- `bot_turn()` and `play_bot()` let bots play it. In a test match your own seat's bot clicks the real buttons.
- `Table.look()` moves a player's camera, `Table.seat_of()` is the space they sit in.
- `session.heads` turns heads with cameras by itself, in every gamemode. `heads.nod` bends yours on top of that (over a cup, say), and
  `heads.put()` turns a bot's. It doesn't use `session.send()`: the game reads one packet per frame from its own channel, so this has
  one to itself (Steam P2P channel 7, unreliable), and only between players with the same build (`session.same_mod()`). Everyone tells the host,
  who tells everyone. For show only: packets get lost, so never let a rule depend on it.
