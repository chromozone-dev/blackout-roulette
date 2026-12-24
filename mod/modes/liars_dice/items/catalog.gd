## The items that only make sense with dice. Pure data; each one's act (its model and moves) is next to this, what they do
## to the dice is in ../rules/item_round.gd. The rest is like any other item: the briefcase, the places in front of you,
## and clicking on it when it's your turn.
## Ids go on from Russian Roulette's: there can't be a gap (sdk/gun/items/installer.gd).
extends RefCounted

const GameItems = preload("../../../sdk/gun/game_items.gd")

const PEEPHOLE := 18
const RABBITS_FOOT := 19
const PLIERS := 20

const WHOSE := "Pick someone else's cup."
const THEIR_LAST := "It's their last die."
const NEEDS_THEM_ALL := "That bid needs every die on the table."

## "picks": it's for someone else's cup, else it's for yours. "stirs": other dice are under that cup afterwards.
## "waits": the gamemode says when they're done with it.
const CATALOG := [
	{
		"id": PEEPHOLE, "key": "peephole", "name": "PEEPHOLE", "per_player": 1, "on_table": 4, "sounds_like": GameItems.MAGNIFIER,
		"description": "SHOWS YOU ONE DIE UNDER SOMEONE'S CUP.\nEVERYONE SEES YOU LOOK, NOT WHAT YOU SAW.",
		"picks": "Pick whose cup you look into.", "waits": true, "stirs": false,
	},
	{
		"id": RABBITS_FOOT, "key": "rabbits_foot", "name": "RABBIT'S FOOT", "per_player": 1, "on_table": 4, "sounds_like": GameItems.CIGARETTES,
		"description": "SHAKE YOUR CUP AGAIN: ALL NEW DICE.\nWHAT'S BEEN BID STILL STANDS.",
		"waits": true, "stirs": true,
	},
	{
		"id": PLIERS, "key": "pliers", "name": "PLIERS", "per_player": 1, "on_table": 4, "sounds_like": GameItems.HANDSAW,
		"description": "CRUSHES ONE DIE UNDER SOMEONE'S CUP.\nONLY THEY WILL KNOW WHAT IT WAS.",
		"picks": "Pick whose die you crush.", "waits": true, "stirs": true,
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


## {} if it isn't one of these.
static func spec(id: int) -> Dictionary:
	for item in CATALOG:
		if item.id == id:
			return item
	return {}


static func needs_target(id: int) -> bool:
	return spec(id).has("picks")


static func stirs(id: int) -> bool:
	return spec(id).stirs


## Why this one is no use there, or "". From what everyone knows: `dice`: how many are under each cup, {socket: how many},
## `standing`: the bid to beat, {} if there's none.
static func refusal(id: int, socket: int, target, dice: Dictionary, standing: Dictionary) -> String:
	if not needs_target(id):
		return ""
	if not target is int or target == socket or dice.get(target, 0) < 1:
		return WHOSE
	if id == PLIERS:
		if dice[target] < 2:
			return THEIR_LAST
		# With one less it couldn't be true any more, and calling it would be free.
		if standing.get("count", 0) >= dice.values().reduce(func(sum, n): return sum + n, 0):
			return NEEDS_THEM_ALL
	return ""


## Whose cup they can use it at now.
static func open_to(id: int, socket: int, dice: Dictionary, standing: Dictionary) -> Array:
	if not needs_target(id):
		return [socket] if dice.get(socket, 0) > 0 else []
	return dice.keys().filter(func(s): return refusal(id, socket, s, dice, standing) == "")
