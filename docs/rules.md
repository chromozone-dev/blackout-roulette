# Rules

Who drinks is fixed per rule. Presets change whether a rule is on and how hard it hits.
"Others" means everyone else at the table, including players who are already out.

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `brave_blank` | Brave Blank | Shoot yourself when a live is **more likely than not** (above `brave_blank_threshold`, 50%), without having checked the shell, and hit a blank | Others | 1 sip | 1 sip | 2 sips |
| `hubris` | Hubris | Shoot yourself at even odds or worse, unchecked, and take a live | You | off | 1 sip | 2 sips |
| `cold_feet` | Cold Feet | Shoot someone else when a **blank** was more likely (the mirror of Brave Blank), without having checked the shell | You | 1 sip | 1 sip | 2 sips |
| `misfire` | Misfire | Shoot someone else with a blank (unless Cold Feet or Wasted Saw already called it) | You | off | off | 2 sips |
| `bottoms_up` | Bottoms Up | Use a beer (stolen ones too) | You | 3 sips | chug | chug |
| `moonshine` | Moonshine | Drink the Moonshine (new item; only when everyone has the mod), good batch or bad | You | 3 sips | shot | shot |
| `liquid_courage` | Liquid Courage | Your Liquid Courage (new item) saves you from a live you fired at yourself: no charge lost, drink instead. Drinking the flask is only announced | You | 3 sips | shot | shot |
| `round_on_the_house` | Round on the House | Someone uses Round on the House (new item; they get a charge back) | Others | 1 sip | 2 sips | 3 sips |
| `flatline` | Flatline | Lose your last charge | You | 3 sips | shot | chug |
| `last_rites` | Last Rites | Someone loses their last charge | Others | off | off | 2 sips |
| `took_a_live` | Took a Live | Get hit by a live round | You | off | off | 2 sips |
| `first_blood` | First Blood | Be the first to lose a charge in a round | You | off | off | 2 sips |
| `kill_shot` | Kill Shot | Take someone else's last charge | You hand out | 1 sip | 2 sips | 3 sips |
| `sawed_off` | Sawed Off | Get hit by someone else's sawed-off live round | You | 1 sip | 2 sips | 3 sips |
| `wasted_saw` | Wasted Saw | Saw off the barrel, then fire a blank | You | 1 sip | 2 sips | 3 sips |
| `smokers_cough` | Smoker's Cough | Smoke cigarettes at full health | You | 1 sip | 1 sip | 2 sips |
| `self_own` | Self-Own | Invert a shell, then take it yourself as a live | You | 2 sips | shot | chug |
| `pickpocket` | Pickpocket | Get robbed with adrenaline | You | 1 sip | 1 sip | 2 sips |
| `jammed` | Jammed | Get jammed | You | 1 sip | 1 sip | 2 sips |
| `reversal` | Reversal | You were up next when someone used the remote | You | 1 sip | 1 sip | 2 sips |
| `prophecy` | Prophecy | Pull the trigger on a shell someone else's burner phone already revealed | You | off | off | 2 sips |
| `untouchable` | Untouchable | Three self-blanks in a row, reloads included | You hand out | 2 sips | 3 sips | 4 sips |
| `clean_sweep` | Clean Sweep | Win a round without losing a charge (healing it back doesn't count) | Others | 1 sip | 2 sips | 3 sips |
| `by_a_thread` | By a Thread | Win a round on your last charge | You hand out | 1 sip | 2 sips | 3 sips |
| `closing_time` | Closing Time | The final round: every sip counts double | — | off | x2 | x2 |

**Sober** is Standard with every drink turned into water (a chug or a shot becomes one sip of water).

## New items

Only when every player has the same mod version (see [settings.md](settings.md)).

- **Moonshine**: 50% to regain 2 charges, otherwise lose 1. It can't take your last charge.
- **Liquid Courage**: the next live round you fire at yourself this round costs no charge (you
  still black out for a moment). It doesn't help when someone else shoots you, and it's gone at
  the end of the round. You can't drink a second while the first is unspent. A save still counts
  as a live for the odds, but not for Hubris, Took a Live, First Blood, Self-Own or Flatline.
- **Round on the House**: regain 1 charge (up to what you started the round with); everyone
  else drinks.

## What counts as "checked"

The referee tracks what each player knows about the shell in the chamber:

- **Magnifying glass**: you know it.
- **Burner phone**: you know that shell once it reaches the chamber.
- **Inverter**: flips the odds for everyone. If you already knew the shell, you know the flip.
  Inverting alone tells you nothing.
- **Counting**: when only one kind of shell is left, the odds are 0% or 100%. That's not
  "checking", but it also can't make a Brave Blank (a 100% live is never a blank).

The odds are the ones you could work out at the table: the announced live/blank count, minus
every shell that has come out (shot or ejected by beer).

## Not tracked by the mod

- Handouts (Untouchable, Kill Shot, By a Thread): the player names who drinks out loud. They
  aren't on the tab.
- Anything said on voice. Bring your own house rules on top.
