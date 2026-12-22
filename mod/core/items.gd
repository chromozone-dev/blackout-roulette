## Blackout Roulette's own items: the catalog. Pure data, shared by the installer
## (game/items), the item hook, the referee and the settings.
##
## The game's multiplayer items are ids 1-10. Moonshine reuses 7 (singleplayer's expired
## medicine, which multiplayer never hands out); the others get new ids from 11 up. The game
## sizes almost everything that's indexed by item id from its item list, which the installer
## extends; the one fixed-size array (the table's item counts) is widened by the game-state hook.
extends RefCounted

const ADRENALINE := 8 # the game's
const MOONSHINE := 7
const LIQUID_COURAGE := 11
const ROUND_ON_THE_HOUSE := 12

## Settings key -> {id, name (as the game shows it), label (in sentences), description (the item's tooltip),
## per_player (how many one player can hold), on_table (how many on the whole table)}.
const CATALOG := {
	"moonshine": {
		"id": MOONSHINE, "name": "MOONSHINE", "label": "Moonshine", "per_player": 1, "on_table": 32,
		"description": "50% CHANCE TO REGAIN 2 CHARGES.\nIF NOT, LOSE 1. CAN'T KILL YOU.\nTAKE A SHOT EITHER WAY.",
	},
	"liquid_courage": {
		"id": LIQUID_COURAGE, "name": "LIQUID COURAGE", "label": "Liquid Courage", "per_player": 1, "on_table": 32,
		"description": "THE NEXT LIVE YOU FIRE AT YOURSELF\nCOSTS NO CHARGE. THIS ROUND ONLY.\nIT COSTS YOU A SHOT INSTEAD.",
	},
	"round_on_the_house": {
		"id": ROUND_ON_THE_HOUSE, "name": "ROUND ON THE HOUSE", "label": "Round on the House", "per_player": 1, "on_table": 32,
		"description": "REGAIN 1 CHARGE.\nEVERYONE ELSE DRINKS.",
	},
}
const ORDER := ["moonshine", "liquid_courage", "round_on_the_house"]
## What each one does, in a sentence (the F1 menu).
const ITEM_HELP := {
	"moonshine": "Moonshine: a coin flip between 2 charges back and losing 1 (it can't kill you)",
	"liquid_courage": "Liquid Courage: the next live you fire at yourself this round costs no charge",
	"round_on_the_house": "Round on the House: 1 charge back, and everyone else drinks",
}

## The table's per-id item counts need at least this many entries.
const SLOTS := 13


static func is_ours(id: int) -> bool:
	return key_of(id) != ""


static func key_of(id: int) -> String:
	for key in CATALOG:
		if int(CATALOG[key].id) == id:
			return key
	return ""


static func name_of(key: String) -> String:
	return String(CATALOG[key].name) if CATALOG.has(key) else key.to_upper()


static func label_of(key: String) -> String:
	return String(CATALOG[key].label) if CATALOG.has(key) else key


## Round on the House: one charge back, never past the round's starting charges.
static func house_heal(health: int, max_health: int) -> int:
	return clampi(1, 0, maxi(max_health - health, 0))


## Whether adrenaline has anything to take: `ids` are the other players' items, `invalid` the
## game's per-id list of what can't be used now. Adrenaline itself can't be stolen.
static func can_steal(ids: Array, invalid: Array) -> bool:
	return ids.any(func(id): return id != ADRENALINE and not (id < invalid.size() and invalid[id]))
