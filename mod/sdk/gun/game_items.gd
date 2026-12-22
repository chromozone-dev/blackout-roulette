## The game's own multiplayer items, by id.
extends RefCounted

const HANDSAW := 1
const MAGNIFIER := 2
const JAMMER := 3
const CIGARETTES := 4
const BEER := 5
const PHONE := 6
const MEDICINE := 7 ## singleplayer's; multiplayer has the slot but never hands it out
const ADRENALINE := 8
const INVERTER := 9
const REMOTE := 10


## Whether adrenaline has anything to take: `ids` are the other players' items, `invalid` the
## game's per-id list of what can't be used now. Adrenaline itself can't be stolen.
static func can_steal(ids: Array, invalid: Array) -> bool:
	return ids.any(func(id): return id != ADRENALINE and not (id < invalid.size() and invalid[id]))
