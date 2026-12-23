## The items that only make sense with the revolver. Pure data; each one's act (its model and moves) is next to this.
## Ids go on from Last Call's drinks: there can't be a gap (sdk/gun/items/installer.gd).
extends RefCounted

const GameItems = preload("../../../sdk/gun/game_items.gd")

const GUN_OIL := 13
const LOOSE_ROUND := 14
const BAD_PENNY := 15
const DENTISTS_MIRROR := 16
const TOE_TAG := 17

const CATALOG := [
	{
		"id": GUN_OIL, "key": "gun_oil", "name": "GUN OIL", "per_player": 1, "on_table": 4, "sounds_like": GameItems.BEER,
		"description": "SPINS THE CYLINDER AGAIN.\nALL SIX CHAMBERS ARE BACK IN PLAY.",
	},
	{
		"id": LOOSE_ROUND, "key": "loose_round", "name": "LOOSE ROUND", "per_player": 1, "on_table": 4, "sounds_like": GameItems.CIGARETTES,
		"description": "ANOTHER LIVE ROUND GOES IN.\nNOT IN THE CHAMBER YOU'RE ABOUT TO PULL.",
	},
	{
		"id": BAD_PENNY, "key": "bad_penny", "name": "BAD PENNY", "per_player": 1, "on_table": 4, "sounds_like": GameItems.MAGNIFIER,
		"description": "HEADS: THE GUN PASSES YOU BY.\nTAILS: YOU PULL TWICE.",
	},
	{
		"id": DENTISTS_MIRROR, "key": "dentists_mirror", "name": "DENTIST'S MIRROR", "per_player": 1, "on_table": 4, "sounds_like": GameItems.MAGNIFIER,
		"description": "SHOWS THE CHAMBER YOU'RE ABOUT TO PULL.\nONLY YOU SEE WHAT'S IN IT.",
	},
	{
		"id": TOE_TAG, "key": "toe_tag", "name": "TOE TAG", "per_player": 1, "on_table": 4, "sounds_like": GameItems.CIGARETTES,
		"description": "YOU PICK WHO GETS THE GUN AFTER YOU.",
		"picks": "Pick who gets the gun after you.",
	},
]


static func ids() -> Array:
	return CATALOG.map(func(item): return item.id)


## With what they're made by, for the installer. `acts`: {key: script}.
static func specs(maker: Script, acts: Dictionary) -> Array:
	return CATALOG.map(func(item):
		var spec: Dictionary = item.duplicate()
		spec.merge({"maker": maker, "act": acts[item.key]})
		return spec)
