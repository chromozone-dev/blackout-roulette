## What's in the revolver, as the game keeps it: its list of shells is the chambers still to come, the
## one in line with the barrel first, and "blank" is an empty one. Only the host has it. Pure logic.
extends RefCounted

const CHAMBERS := 6
const LIVES := 1

const LIVE := "live"
const EMPTY := "blank"


## The live rounds the host asked for in the match customization, or the usual one if it's left alone.
static func lives_for(customization: Dictionary, round_index: int, load_index: int) -> int:
	for r in customization.get("round_property_array", []):
		if int(r.get("round_index", -1)) != round_index:
			continue
		for l in r.get("shell_load_properties", []):
			if int(l.get("sequence_index", -1)) == load_index and int(l.get("number_of_lives", -1)) > 0:
				return mini(int(l.number_of_lives), CHAMBERS - 1)
	return LIVES


## What everyone sees go in.
static func shown(lives: int) -> Array:
	return range(CHAMBERS).map(func(i): return LIVE if i < lives else EMPTY)


## Loaded and spun: where it stops is as good as any other place.
static func spun(lives: int, rng: RandomNumberGenerator) -> Array:
	var out := shown(lives)
	for i in range(out.size() - 1, 0, -1): # shuffle() has its own dice; ours can be seeded
		var j := rng.randi_range(0, i)
		var was = out[i]
		out[i] = out[j]
		out[j] = was
	return out


## Spun again halfway: the chambers that have been pulled are back in it, empty, and so is every live round
## that hasn't gone off.
static func spun_again(chambers: Array, rng: RandomNumberGenerator) -> Array:
	return spun(chambers.count(LIVE), rng)


## Another live round goes in, in any empty chamber but the one in line. False if there's none.
static func slip_in(chambers: Array, rng: RandomNumberGenerator) -> bool:
	var free := range(1, chambers.size()).filter(func(i): return chambers[i] == EMPTY)
	if free.is_empty():
		return false
	chambers[free[rng.randi_range(0, free.size() - 1)]] = LIVE
	return true


## No live round left to find: time to load it again.
static func is_spent(chambers: Array) -> bool:
	return not LIVE in chambers


## Is that it for this load, once the chamber in line has had its turn? One bang is all it's good for,
## even if there's another live round in there (the host asked for more, or someone's inverter made one).
static func over_after_next(chambers: Array) -> bool:
	return is_spent(chambers.slice(1)) or chambers[0] == LIVE
