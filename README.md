# Blackout Roulette

**Mutations** and **gamemodes** for **Buckshot Roulette** multiplayer (v2.2.0.6). Pick them with
**F1** in the lobby.

- **Last Call** (on by default): the drinking game.
- **Double Barrel**: a side-by-side with two shells, one live and one blank. You pick the barrel.
  Fast rounds. Works with or without the drinking. Every player needs the mod.
- **Russian Roulette** (a gamemode of its own): a revolver, one round, six chambers. You can only
  shoot yourself. Works with or without the drinking. Every player needs the mod.
- **Liar's Dice** (a gamemode too): five dice each under a cup. Bid, bluff, call the liar, or call it spot on.
  Works with or without the drinking. Every player needs the mod.
- **Liar's Deck** (and another one): five cards and a revolver each. Play what the table asks for, or lie about it.
  Works with or without the drinking. Every player needs the mod.

Whatever you play, everyone's head turns with their camera, so you can see who's looking at you (between
players with the same zip).

## Last Call

The mod tracks the real odds and what each player knows, and calls out who drinks the moment it
happens, on everyone's screen. Hold **Tab** for the match's bar tab.

- **House rules:** Brave Blank (survive a 50/50 or worse on yourself, everyone else drinks), Bottoms Up
  (beer = 2 sips), Last Orders (die in the last round = shot), and more: [docs/rules.md](docs/rules.md).
- **New items:** Moonshine (50% to regain 2 charges, otherwise lose 1; you drink either way),
  Liquid Courage (the next live you fire at yourself costs a drink, not a charge) and Round on
  the House (a charge back, everyone else drinks).
- **Don't want it?** Press **X** on one of your own drinks to pour it out instead, for a sip.
- **Presets:** Casual, Standard (a drink or so and a shot per game), Degenerate, Sober. Press **F1** in the lobby to change any
  rule; in a match F1 shows the rules in play.
- **The host referees.** Friends without the mod can still join; they just don't see calls.
  New items only appear when every player installed the same zip.

## Double Barrel

- **Pick a barrel** with the mouse wheel, **Q** / **E** or LB / RB, then shoot as usual. The two
  barrels at the bottom right show what's still loaded.
- **It reloads as soon as the live is gone,** so nobody is handed a sure blank.
- **Both barrels:** once a round each, fire the two together for a sure hit. With Last Call on it
  costs you 4 sips.
- **Magnifying glass, beer and inverter** work on the barrel you picked. No burner phone.
- **Recommended settings:** 2 charges and 2 items every other load. The mod puts them into the game's
  CUSTOMIZE MATCH SETTINGS for you, whatever you play, and you can change them there.

More in [docs/mutations.md](docs/mutations.md).

## Russian Roulette

- **One live round,** loaded and spun in front of everyone. On your turn, put it to your own head
  and pull.
- **A click** passes it on. **A bang** costs a charge, and it's loaded and spun again.
- **Last one alive** wins the round.
- **Its own items:** Gun Oil (spins the cylinder again), Loose Round (another live goes in, but not
  in your chamber), Bad Penny (heads: the gun passes you by; tails: you pull twice), Dentist's Mirror
  (a look into your chamber, for your eyes only) and Toe Tag (you pick who's next).
- **With Last Call on,** every click puts a sip in the pot. The bang drinks it.

More in [docs/gamemodes.md](docs/gamemodes.md).

## Liar's Dice

- **You only see your own dice.** Bid on what's under all the cups together: "four fives". Ones are wild.
- **Forgot them?** Hold **E** to peek under your cup. The others see you do it, but not your dice.
- **Go higher, or call the liar.** Then every cup comes up, and whoever was wrong puts the revolver to their own head.
- **Or call it spot on:** exactly that many. If you're right, everyone else has to. If not, you do.
- **Whoever lost opens the next hand.**
- **Five new dice each** for the next hand. Last one alive wins the round.
- **Its own items** in the briefcase: the Peephole (see one die under someone's cup), the Rabbit's Foot (shake yours again) and the
  Pliers (crush one of someone's dice).
- **With Last Call on,** every raise puts a sip in the pot. Whoever loses the hand drinks it.

All the rules: [docs/liars-dice.md](docs/liars-dice.md).

## Liar's Deck

- **Five cards each,** and the table asks for aces, kings or queens. Play one to three face down: you always claim they're right.
- **Call the liar,** and those cards are turned over. Whoever was wrong puts their own revolver to their head.
- **One live in six,** and it isn't spun again until it goes off: every click makes your next pull worse.
- **The Master:** get called on it, and you pick who to shoot. **Chaos:** everyone picks someone, and all the guns go off at once.
- **One charge each.** Last one alive wins the round. No items.
- **With Last Call on,** every play puts a sip in the pot. Whoever has to pull their own trigger drinks it.

All the rules: [docs/liars-deck.md](docs/liars-deck.md).

## Install (every player)

Windows, Buckshot Roulette on Steam. Download the latest `BlackoutRoulette-<version>.zip`,
close the game, extract the zip (right-click, Extract All) and double-click **Install.cmd**. It finds the game, copies the mod in and
adds an `override.cfg` next to the game. **Uninstall.cmd** removes both.

Then launch the game from Steam as usual. The screen names the mutations and the host's rules when a
match starts. Everyone needs the same zip for Russian Roulette, Liar's Dice, Liar's Deck, Double Barrel and the new items; press **F1** in
the lobby to see your version.

## More

- [docs/gamemodes.md](docs/gamemodes.md): how each gamemode plays
- [docs/mutations.md](docs/mutations.md): what each mutation changes
- [docs/rules.md](docs/rules.md): every rule and what each preset does
- [docs/settings.md](docs/settings.md): the host's settings file
- [docs/development.md](docs/development.md): installing from the repo, tests, bot matches,
  releases, how the mod works
- [docs/sdk.md](docs/sdk.md): adding a mutation or a gamemode

## License

[MIT](LICENSE). An unofficial fan mod: Buckshot Roulette belongs to its developer, Mike Klubnika,
and none of the game's files are in this repo.
