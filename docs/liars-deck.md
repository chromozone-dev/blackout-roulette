# Liar's Deck

A gamemode without items: the host picks it in the lobby (**F1**), and everyone needs the mod. Otherwise that match is Buckshot
Roulette, and the host is told who's missing it.

Five cards and a revolver of your own. One charge each. Last one alive wins the round.

- **A hand:** everyone gets five cards, and the table asks for one rank: aces, kings or queens. It's a new one every hand.
- **Your turn:** play one to three cards face down. You always say they're what the table asks for, true or not. You can't pass.
- **Or call the last player a liar.** Only the cards they just played are turned over.
- **It was a lie:** they put their own revolver to their head and pull the trigger. **It was true:** you do.
- **Whoever had to pull** opens the next hand, or the next player if that killed them. The first cards of a hand are the safest
  to play, so you're rarely caught twice in a row.
- **Out of cards?** You're safe, and skipped. If you're the only one who still has any, you have to call.

## The guns

Everyone's revolver has **one live in six chambers**, spun when it's loaded, and lies next to them. It isn't spun again until it has gone
off, so every click makes your next pull worse: 1 in 6, 1 in 5, and so on. The sixth is certain. After a bang it's loaded and spun again, in
front of everyone.

**How often a gun has clicked** is over its owner's head, from **1/6** to **5/6**. At 5/6 the next pull is the live. Yours is on the
table next to your gun.

## The deck

22 cards, so with four players two of them stay in the deck and nobody knows which.

| Card | How many | |
|---|---|---|
| Ace, king, queen | 6 each | true if it's what the table asks for |
| Joker | 2 | always true |
| **Master** | 1 | if you're called on it, **you pick who to shoot** |
| **Chaos** | 1 | if you're called on it, **everyone picks someone, and all the guns go off at once** |

Master and Chaos are always **played on their own**, and only do something if someone calls you on them. If nobody does, they're gone. Neither
counts as a lie, so nobody has to pull their own trigger, and whoever called opens the next hand.

- **You shoot with your own gun,** at the odds it's at. Nobody hears who anyone picked until everyone has.
- **All at once** means that you still fire if you're hit. Two bullets cost no more than one.
- **Nobody left?** Then nobody wins the round. It happens about once in 250 rounds.

## At the table

- **Only the last play** lies in front of someone: those are the cards you can call. Once the next player has played, they go onto the pile
  in the middle. The corner of the screen shows whose table it is and the last claim, until the guns come up.
- **Pick cards** by clicking them, or with **1** to **5** (or the arrows and Space). Then **PLAY** (Enter) or **LIAR!** (L).
- **Shooting someone:** click their name (or use the arrows) and you look at them, with your revolver up. Then **FIRE** (Enter).
- With a controller: the pad and X to pick, A to play or fire, Y for liar.

What everyone says is on the screen in the box the dealer talks in when you play alone, each in their own voice.

**No cheating.** The host's machine deals, and yours only ever gets your own cards. The others see how many you play and which places in your
hand they come from, not what they are. Where the live is in a gun only the host knows, and your screen never shows it.

**If someone leaves** in the middle of a hand, that hand is called off. Nobody's cards are shown and nobody shoots.

## How long it takes

A round with bots, at 8 seconds a turn and 20 a hand:

| Players | Charges | Hands | Minutes (most rounds) | The first one out watches for | Nobody left |
|---|---|---|---|---|---|
| **4** | **1** | 11 | 14 (8 to 20) | 60% of it | 0.4% |
| 4 | 2 | 22 | 29 (21 to 38) | 45% | 0.5% |
| 3 | 1 | 8 | 10 (4 to 15) | 45% | 0.7% |
| 2 | 1 | 4 | 5 (1 to 9) | | 1.2% |

More charges are up to the host (the game's match customization). The numbers come from `tools/liars_deck_sim.gd`, and people don't play
like bots: call more often, and hands get shorter.

## With Last Call

Every play puts a sip in the pot (your first of each hand is free), and whoever has to pull their own trigger drinks it. Lying with
nothing, catching liars, Chaos and a Master that only clicks have their own calls: [rules.md](rules.md#liars-deck).
