# Blackout Roulette

**Mutations** and **gamemodes** for **Buckshot Roulette** multiplayer (v2.2.0.6). Pick them with
**F1** in the lobby.

- **Last Call** (on by default): the drinking game.
- **Double Barrel**: a side-by-side with two shells, one live and one blank. You pick the barrel.
  Fast rounds. Works with or without the drinking. Every player needs the mod.
- **Russian Roulette** (a gamemode of its own): a revolver, one round, six chambers. You can only
  shoot yourself. Works with or without the drinking. Every player needs the mod.

## Last Call

The mod tracks the real odds and what each player knows, and calls out who drinks the moment it
happens, on everyone's screen. Hold **Tab** for the match's bar tab.

- **House rules:** Brave Blank (beat the odds on yourself, everyone else drinks), Bottoms Up
  (beer = 4 sips), Flatline (lose your last charge = shot), and more: [docs/rules.md](docs/rules.md).
- **New items:** Moonshine (50% to regain 2 charges, otherwise lose 1; you drink either way),
  Liquid Courage (the next live you fire at yourself costs a drink, not a charge) and Round on
  the House (a charge back, everyone else drinks).
- **Don't want it?** Press **X** on one of your own drinks to pour it out instead, for a sip.
- **Presets:** Casual, Standard (a drink or so per round), Degenerate, Sober. Press **F1** in the lobby to change any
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
- **Recommended settings:** 2 charges and 2 items every other load, unless you set your own in the
  game's match customization.

More in [docs/mutations.md](docs/mutations.md).

## Russian Roulette

- **One live round,** loaded and spun in front of everyone. On your turn, put it to your own head
  and pull.
- **A click** passes it on. **A bang** costs a charge, and it's loaded and spun again.
- **Last one alive** wins the round.
- **With Last Call on,** every click puts a sip in the pot. The bang drinks it.

More in [docs/gamemodes.md](docs/gamemodes.md).

## Install (every player)

Windows, Buckshot Roulette on Steam. Download the latest `BlackoutRoulette-<version>.zip`,
close the game, extract the zip (right-click, Extract All) and double-click **Install.cmd**. It finds the game, copies the mod in and
adds an `override.cfg` next to the game. **Uninstall.cmd** removes both.

Then launch the game from Steam as usual. A card names the mutations and the host's rules when a
match starts. Everyone needs the same zip for Russian Roulette, Double Barrel and the new items; press **F1** in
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
