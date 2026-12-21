# Rules

Who drinks is fixed per rule. Presets change whether a rule is on and how hard it hits.
"Others" means everyone else at the table, including players who are already out.

| Id | Rule | Trigger | Who | Casual | Standard | Degenerate |
|---|---|---|---|---|---|---|
| `brave_blank` | Brave Blank | Shoot yourself when a live is **more likely than not** (above `brave_blank_threshold`, 50%), without having checked the shell, and hit a blank | Others | 1 sip | 1 sip | 2 sips |
| `hubris` | Hubris | Shoot yourself at even odds or worse, unchecked, and take a live | You | off | 1 sip | 2 sips |
| `bottoms_up` | Bottoms Up | Use a beer (stolen ones too) | You | 3 sips | chug | chug |
| `moonshine` | Moonshine | Drink the Moonshine (new item; only when everyone has the mod), good batch or bad | You | 3 sips | shot | shot |
| `flatline` | Flatline | Lose your last charge | You | 3 sips | shot | chug |
| `last_rites` | Last Rites | Someone loses their last charge | Others | off | off | 2 sips |
| `took_a_live` | Took a Live | Get hit by a live round | You | off | off | 2 sips |
| `sawed_off` | Sawed Off | Get hit by someone else's sawed-off live round | You | 1 sip | 2 sips | 3 sips |
| `wasted_saw` | Wasted Saw | Saw off the barrel, then fire a blank | You | 1 sip | 2 sips | 3 sips |
| `smokers_cough` | Smoker's Cough | Smoke cigarettes at full health | You | 1 sip | 1 sip | 2 sips |
| `self_own` | Self-Own | Invert a shell, then take it yourself as a live | You | 2 sips | shot | chug |
| `pickpocket` | Pickpocket | Get robbed with adrenaline | You | 1 sip | 1 sip | 2 sips |
| `jammed` | Jammed | Get jammed | You | 1 sip | 1 sip | 2 sips |
| `reversal` | Reversal | You were up next when someone used the remote | You | 1 sip | 1 sip | 2 sips |
| `prophecy` | Prophecy | Pull the trigger on a shell someone else's burner phone already revealed | You | off | off | 2 sips |
| `untouchable` | Untouchable | Three self-blanks in a row | You hand out | 2 sips | 3 sips | 4 sips |
| `clean_sweep` | Clean Sweep | Win a round without losing a charge | Others | 1 sip | 2 sips | 3 sips |
| `closing_time` | Closing Time | The final round: every sip counts double | — | off | x2 | x2 |

**Sober** is Standard with every drink turned into water (a chug or a shot becomes one sip of water).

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

- Untouchable's handout: the shooter names who drinks out loud. It isn't on the tab.
- Anything said on voice. Bring your own house rules on top.
