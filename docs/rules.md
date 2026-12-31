# Rules

What [Last Call](mutations.md) calls. Each [gamemode](gamemodes.md) has its own rules:
[Buckshot Roulette](#buckshot-roulette), [Russian Roulette](#russian-roulette), [Liar's Dice](#liars-dice), [Liar's Deck](#liars-deck). Who drinks is fixed per rule. Presets change how hard a rule hits, and which are on: what's off is
there to switch on in the menu (F1).
"Others" means everyone else at the table, including players who are already out.

## Buckshot Roulette

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `brave_blank` | Brave Blank | Shoot yourself at **even odds or worse** (from `brave_blank_threshold`, 50%), without having checked the shell, and hit a blank | Others | 1 sip | 1 sip | 2 sips |
| `hubris` | Hubris | The same bet, lost: you take a live | You | off | 1 sip | 2 sips |
| `cold_feet` | Cold Feet | Shoot someone else when a **blank** was more likely (the mirror of Brave Blank), without having checked the shell | You | off | 1 sip | 2 sips |
| `misfire` | Misfire | Shoot someone else with a blank (unless Cold Feet or Wasted Saw already called it) | You | off | off | off |
| `bottoms_up` | Bottoms Up | Use a beer (stolen ones too) | You | 1 sip | 2 sips | chug |
| `moonshine` | Moonshine | Drink the Moonshine (new item; only when everyone has the mod), good batch or bad | You | 2 sips | shot | shot |
| `liquid_courage` | Liquid Courage | Your Liquid Courage (new item) saves you from a live you fired at yourself: no charge lost, drink instead. Drinking the flask is only announced | You | 1 sip | 2 sips | shot |
| `round_on_the_house` | Round on the House | Someone uses Round on the House (new item; they get a charge back) | Others | 1 sip | 1 sip | 2 sips |
| `pour_one_out` | Pour One Out | Pour out a drink you don't want (below). Off: pouring is free | You | 1 sip | 1 sip | 2 sips |
| `flatline` | Flatline | Lose your last charge, unless it's the last round | You | 1 sip | 1 sip | shot |
| `last_orders` | Last Orders | The same, in the **last round** of a match (or the only one). Off: that's a Flatline too | You | 2 sips | shot | chug |
| `last_rites` | Last Rites | Someone loses their last charge | Others | off | off | off |
| `took_a_live` | Took a Live | Get hit by a live round | You | off | off | off |
| `first_blood` | First Blood | Be the first to lose a charge in a round | You | off | off | off |
| `kill_shot` | Kill Shot | Take someone else's last charge | You hand out | off | 1 sip | 2 sips |
| `sawed_off` | Sawed Off | Get hit by someone else's sawed-off live round | You | off | off | off |
| `wasted_saw` | Wasted Saw | Saw off the barrel, then fire a blank | You | off | 1 sip | 2 sips |
| `smokers_cough` | Smoker's Cough | Smoke cigarettes at full health | You | off | off | off |
| `self_own` | Self-Own | Invert a shell, then take it yourself as a live | You | 1 sip | 3 sips | chug |
| `pickpocket` | Pickpocket | Get robbed with adrenaline | You | off | off | off |
| `jammed` | Jammed | Get jammed | You | off | off | off |
| `reversal` | Reversal | You were up next when someone used the remote | You | off | off | off |
| `prophecy` | Prophecy | Pull the trigger on a shell someone else's burner phone already revealed | You | off | off | off |
| `untouchable` | Untouchable | Three self-blanks in a row, reloads included | You hand out | 1 sip | 1 sip | 2 sips |
| `clean_sweep` | Clean Sweep | Win a round without losing a charge (healing it back doesn't count) | Others | 1 sip | 1 sip | 2 sips |
| `by_a_thread` | By a Thread | Win a round on your last charge | You hand out | 1 sip | 1 sip | 2 sips |
| `both_barrels` | Both Barrels | Fire both barrels at once ([Double Barrel](mutations.md) only, once a round) | You | 2 sips | 4 sips | 5 sips |
| `closing_time` | Closing Time | The last round of a match with more than one: every sip counts double | — | off | off | x2 |

**Sober** is Standard with every drink turned into water (a shot becomes one sip of water).

## Russian Roulette

Nobody picks a target here, so the rules are about luck, nerve and what you knew.

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `the_pot` | The Pot | Clicks fill the pot, and whoever gets the live drinks it. If a load ends without a bang, the pot stays for the next. It's the glass by your left hand, and starts empty each round | You | 1 sip every 5 clicks | 1 sip every 3 clicks | 2 sips every 3 clicks |
| `brave_blank` | Brave Blank | Pull at **even odds or worse** (from `brave_blank_threshold`, 50%: the fifth chamber), without knowing what's coming, and hear a click | Others | 1 sip | 1 sip | 2 sips |
| `short_straw` | Short Straw | Get the live on the very first pull of a load (unless you put it there with an inverter) | You hand out | off | 1 sip | 2 sips |
| `untouchable` | Untouchable | Six clicks in a row, reloads included: a whole cylinder's worth | You hand out | off | 1 sip | 2 sips |
| `silent_witness` | Silent Witness | You knew a chamber was live (from your burner phone, or the mirror), and someone else found out | You | off | 1 sip | 2 sips |
| `self_own` | Self-Own | Invert a chamber, then get a live out of it | You | 1 sip | 3 sips | chug |
| `reversal` | Reversal | Someone uses the remote, and the gun comes back to you | You | off | off | off |
| `pickpocket` | Pickpocket | Get robbed with adrenaline | You | off | off | off |

`moonshine`, `liquid_courage`, `round_on_the_house`, `pour_one_out`, `flatline`, `last_orders`, `last_rites`, `took_a_live`,
`first_blood`, `clean_sweep`, `by_a_thread` and `closing_time` are the same as in Buckshot Roulette. A bang that Liquid
Courage saves you from still empties the pot.

The briefcase holds one Moonshine, one Liquid Courage and one Round on the House **per round**, and no
cigarettes. A load only ever costs one charge, so with more ways to get one back a round wouldn't end.

## Liar's Dice

About bluffing, believing it and being right. A call only comes once all the dice are on the table, so it never gives anything away.

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `the_pot` | The Pot | Raises fill the pot (opening is free), and whoever loses the hand drinks it: after a right spot on that's everyone but the caller, all of it each. If a hand is called off, the pot stays for the next. It's the glass by your left hand, and starts empty each round | You | 1 sip every 3 raises | 1 sip every 2 raises | 2 sips every 2 raises |
| `bald_faced_lie` | Bald-Faced Lie | Get caught bidding a number you have **none** of. A one under your cup counts as having some | You | 1 sip | 2 sips | chug |
| `lie_detector` | Lie Detector | Catch your second liar in a round (then count again) | You hand out | 1 sip | 1 sip | shot |
| `long_shot` | Long Shot | Get called on a bid that was **unlikely** (below `long_shot_threshold`, 25%, for someone who hasn't seen any dice), and it's true | Others | off | 1 sip | 2 sips |
| `dead_on` | Dead On | Get called on a bid that's exactly right, not one die more | You hand out | off | 1 sip | 2 sips |
| `bullseye` | Bullseye | Call it spot on, and it is | You hand out | 1 sip | 2 sips | 3 sips |
| `poker_face` | Poker Face | Bid a number you have none of, get raised instead of called, and don't lose the hand. If several did, the last one | You hand out | off | 1 sip | 2 sips |

`moonshine`, `liquid_courage`, `round_on_the_house`, `pour_one_out`, `flatline`, `last_orders`, `last_rites`, `first_blood`, `clean_sweep`, `by_a_thread` and
`closing_time` are the same as in Buckshot Roulette. So is `pickpocket`.

After The Pot there's at most one call about the bluffing in a hand (after "spot on" only Bullseye or Poker Face can be it): the first that fits, in the order above. A second liar who
turns out to be a Bald-Faced Lie isn't lost to Lie Detector: it comes with the next one you catch.

**How unlikely is it?** With 20 dice on the table, nine of a number is a 19% bid and eight is 34%. With 15 dice, seven is 20%; with
10, five is 21%. For ones it's five of 20 (23%), four of 15 (23%) and three of 10 (22%).

The briefcase holds one Moonshine, one Liquid Courage and one Round on the House **per round**, and no cigarettes: a hand only ever costs
one charge, so with more ways to get one back a round wouldn't end. The dice items don't cost a drink. After the Rabbit's Foot or the Pliers nobody knows any more what
was under that cup when its owner bid, so those bids are never called a Bald-Faced Lie or a Poker Face. Bids made afterwards can be.

## Liar's Deck

About lying, catching it, and what your gun thinks of that. A call about the cards only comes once they're turned over, and one about
the guns once they've all gone off, so nothing is given away.

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `the_pot` | The Pot | Plays fill the pot (everyone's first of a hand is free), and whoever has to pull their own trigger drinks it. After Master that's whoever gets picked, hit or not; after Chaos everyone still in, all of it each. If a hand is called off, the pot stays for the next. It's the glass by your left hand, and starts empty each round | You | 1 sip every 4 plays | 1 sip every 3 plays | 2 sips every 3 plays |
| `bald_faced_lie` | Bald-Faced Lie | Get caught playing two or three cards, and **not one** of them is real. A joker is | You | 1 sip | 2 sips | chug |
| `lie_detector` | Lie Detector | Catch your second liar in a round (then count again). Chaos and Master are no lies | You hand out | 1 sip | 2 sips | shot |
| `bar_fight` | Bar Fight | Chaos gets turned over | Everyone, also who's out | off | 1 sip | 2 sips |
| `not_today` | Not Today | Pull your own trigger at bad odds (from `not_today_threshold`, 33%: the fourth pull since your gun was loaded), and hear a click | You hand out | 1 sip | 2 sips | 3 sips |
| `most_wanted` | Most Wanted | Have two or more guns on you after Chaos, and live. If that's two of you, you both do | You hand out | 1 sip | 2 sips | 3 sips |
| `empty_threat` | Empty Threat | Shoot at someone with the Master, and it only clicks | You | 1 sip | 2 sips | 3 sips |
| `flatline` | Flatline | Lose your last charge, unless it's the last round. If Chaos leaves **nobody** alive, everyone at the table drinks it, once | You | 1 sip | 1 sip | shot |
| `last_orders` | Last Orders | The same, in the **last round** of a match | You | 2 sips | shot | chug |
| `last_rites` | Last Rites | Someone loses their last charge | Others | off | off | off |
| `first_blood` | First Blood | Be the first to lose a charge in a round | You | off | off | off |

`closing_time` is the same as in Buckshot Roulette. With one charge each, Took a Live would be Flatline again, and every winner would
get Clean Sweep and By a Thread, so those aren't here.

After The Pot there's at most one call about the cards in a hand. A second liar who turns out to be a Bald-Faced Lie isn't lost to Lie
Detector: it comes with the next one you catch. If several die at once, there's one call for all of them: nobody was first, so they share
First Blood, and for Last Rites they drink to each other.

There are no items at this table.

## How much is that?

A drink is 12 sips. This is for a **whole game**: three rounds at the recommended match settings, with four players and the new items
on. Standard is meant to be a drink to a drink and a half and about one shot, for each of you. Casual is about a drink and no shots.
Degenerate is three to five drinks, and a few shots.

| Per player, a whole game | Casual | Standard | Degenerate |
|---|---|---|---|
| Buckshot Roulette, 3 charges | 11 sips | 15 sips + 1 shot | 52 sips + 2 shots |
| Double Barrel, 2 charges | 10 sips | 15 sips + 1 shot | 45 sips + 2 shots |
| Russian Roulette, 2 charges | 13 sips | 17 sips + 1 shot | 49 sips + 3 shots |
| Liar's Dice, 2 charges | 14 sips | 21 sips + 1 shot | 57 sips + 3 shots |
| Liar's Deck, 1 charge | 10 sips | 16 sips + 1 shot | 44 sips + 2 shots |

A chug counts as 12 sips. Fewer players drink a bit less each. More charges mean longer rounds and more to drink: with 5 charges each,
Standard in Buckshot Roulette is 22 sips, and two charges each in Liar's Deck are 31.

These are averages from simulated games (`tools/balance.ps1`). One player in ten gets half as much again. Real players are
braver with the gun than simulated ones (more Brave Blanks), and raise less often in Liar's Dice (a smaller pot). `tools/replay_log.gd` puts the log of a real match through the rules again, to see what it would cost now.

## New items

Only when every player has the same mod version (see [settings.md](settings.md)), and not in Liar's Deck.

- **Moonshine**: 50% to regain 2 charges, otherwise lose 1. It can't take your last charge.
- **Liquid Courage**: the next live round you fire at yourself this round costs no charge (you
  still black out for a moment). It doesn't help when someone else shoots you, and it's gone at
  the end of the round. You can't drink a second while the first is unspent. A save still counts
  as a live for the odds, but not for Hubris, Took a Live, First Blood, Self-Own or Flatline.
- **Round on the House**: regain 1 charge (up to what you started the round with); everyone
  else drinks.

In Buckshot Roulette and the other games with items the briefcase holds **one of each per round**.

## Pouring a drink out

Stuck with a drink you won't touch? On your turn, point at one of your own drinks (beer,
Moonshine, Liquid Courage, Round on the House) and press **X** (also X on a controller, Square
on PlayStation). It's poured on the floor: no effect, no shell racked, and it's still your turn.
It costs a sip (Pour One Out). Works only while the new items are on.

## What counts as "checked"

The referee tracks what each player knows about the shell in the chamber:

- **Magnifying glass**: you know it.
- **Burner phone**: you know that shell once it reaches the chamber.
- **Inverter**: flips the odds for everyone. If you already knew the shell, you know the flip.
  Inverting alone tells you nothing.
- **Double Barrel**: the odds are per barrel. Checking one tells you both.
- **Russian Roulette**: there's one live, so hearing about any chamber tells you something about yours.
  Told the fourth is live, you know you're safe until then. Gun Oil makes everyone forget all of it. A Loose Round
  adds a live to the odds from the next chamber on, and an empty one you'd heard about may not be empty anymore.
  The Dentist's Mirror is its magnifying glass: you know the chamber in line, so a click after it is no Brave Blank, and if you
  get out of a live one you saw, you're a Silent Witness once it goes off.
- **Counting**: when only one kind of shell is left, the odds are 0% or 100%. That's not
  "checking", but it also can't make a Brave Blank (a 100% live is never a blank).

The odds are the ones you could work out at the table: the announced live/blank count, minus
every shell that has come out (shot or ejected by beer).

## Not tracked by the mod

- Handouts (Untouchable, Kill Shot, By a Thread, Short Straw, Lie Detector, Dead On, Bullseye, Poker Face, Not Today, Most Wanted): the player names who drinks out loud. They
  aren't on the tab.
- Anything said on voice. Bring your own house rules on top.
