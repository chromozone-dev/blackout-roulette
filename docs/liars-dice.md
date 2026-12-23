# Liar's Dice

A gamemode without items: the host picks it in the lobby (**F1**), and everyone needs the mod. Otherwise that match is Buckshot
Roulette, and the host is told who's missing it.

Five dice each, under a cup. You only see your own. Every bid is about **all** the dice on the table.

- **A hand:** everyone shakes and looks under their own cup. Someone opens with a bid, "four fives": there are
  at least four fives on the table, everyone's together.
- **Your turn:** bid higher, call the last bidder a liar, or call their bid spot on. You can't pass.
- **Bidding higher:** more dice of any number, or as many of a higher number. After four fives: four
  sixes, five twos, or anything above.
- **Ones are wild:** they count as whatever's been bid. Two fives and a one are three fives.
- **"Liar!":** all cups come up and the dice are counted. Fewer than the bid: the bidder loses. As many or more:
  you do.
- **"Spot on!":** you say there are *exactly* as many as they bid. If you're right, everyone else loses. One more or one less: you do.
- **Losing** costs a charge: the revolver turns to you with a live in it, and you put it to your own head. If several lose they take turns,
  around the table from whoever called, the bidder last.
- **Whoever lost opens the next hand**, or the next player if that was their last charge. After a right spot on that's the bidder. The
  opening bid is the hardest one to lose on, so you're rarely caught twice in a row.
- **Last one alive** wins the round.

**Bidding on ones.** Nothing stands in for a one, so they're half as common, and count double:

- You can't open with ones.
- To go to ones, bid at least half as many, rounded up. After seven fives: four ones.
- To go back from ones, bid at least twice as many and one more. After four ones: nine of anything.

You can't bid more dice than there are on the table. Once someone has bid that every die is a one, all that's left
is to call.

**How likely is it?** Any die you can't see counts for a bid one time in three, or one in six for a bid on ones. With 15 dice
you can't see, expect five of any number, plus the ones you hold.

**At the table.** On your turn, set the number with **-** and **+**, click a face, then **BID**. Or click **LIAR!** or **SPOT ON**. The
arrow keys (or WASD), Enter, L and O work too, and so does a controller (RB is spot on).

**Peeking.** Everyone looks at their own dice once after shaking. To look again, at any time in the hand, hold **E** (X on a
controller): your cup tips far enough to see all five. The others see you do it, but not what's under there.

What everyone bids and calls is on the screen in the box the dealer talks in when you play alone, each in their own voice.

**No cheating.** The host's machine rolls the dice, and yours only ever gets your own. Everyone else's arrive when the cups come up,
so a peek tells the others only that you're peeking.

**If someone leaves** in the middle of a hand, that hand is called off. Nobody pays, no dice are shown, and whoever opened it opens
the next one.

## What losing costs

**One charge, always five dice, with 2 charges each.** Decided after playing all three ways with bots. For the usual four
players, 8 seconds a bid and 20 a hand:

| Losing costs | Charges | Hands | Minutes | The first one out watches for |
|---|---|---|---|---|
| **a charge, always five dice** | **2** | 6 | 6 | 3 minutes |
| | 3 | 10 | 9 | 3 minutes |
| a charge and a die | 2 | 6 | 6 | 3 minutes |
| | 3 | 10 | 9 | 3 minutes |
| a die, and a charge for your last one (then five new dice) | 2 | 32 | 27 | 5 minutes |
| | 3 | 48 | 42 | 8 minutes |

With three players, 3 charges take as long as 2 do for four (6 minutes); with two, 4 charges take 4. Losing a die as well
changes nothing but how many dice are on the table, and only losing dice takes far too long. Saying "liar" isn't in these times: if
that takes 8 seconds too, add 1 minute to 6 hands. The numbers come from `tools/liars_dice_sim.gd`.

## With Last Call

Every raise puts a sip in the pot, and whoever loses the hand drinks it: after a right spot on that's everyone but the caller, all of it
each. Getting caught on a lie nobody would have believed, winning with a long shot, seeing through people and calling it spot on have
their own calls: [rules.md](rules.md#liars-dice).

## What's still undecided

- Items of its own. There are none now. Seeing one of someone's dice, or shaking yours again, would suit it; the simulation has
  no items, and any that give charges back make a round longer.
- What happens when someone takes forever: the game has no clock for turns.
- Perudo's special hand for whoever is down to one die was left out: with always five dice it never comes up.
