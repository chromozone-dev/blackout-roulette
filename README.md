# Blackout Roulette

**Last Call**, a drinking-game mode for **Buckshot Roulette** multiplayer (v2.2.0.6).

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

## Install (every player)

Windows, Buckshot Roulette on Steam. Download the latest `BlackoutRoulette-<version>.zip`,
close the game, extract the zip (right-click, Extract All) and double-click **Install.cmd**. It finds the game, copies the mod in and
adds an `override.cfg` next to the game. **Uninstall.cmd** removes both.

Then launch the game from Steam as usual. A **LAST CALL** card names the host's rules when a
match starts. Everyone needs the same zip for the new items to appear; the lobby shows your
version in the bottom-left corner.

## More

- [docs/rules.md](docs/rules.md): every rule and what each preset does
- [docs/settings.md](docs/settings.md): the host's settings file
- [docs/development.md](docs/development.md): installing from the repo, tests, bot matches,
  releases, how the mod works

## License

[MIT](LICENSE). An unofficial fan mod: Buckshot Roulette belongs to its developer, Mike Klubnika,
and none of the game's files are in this repo.
