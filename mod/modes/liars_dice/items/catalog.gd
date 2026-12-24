## The items of Liar's Dice. Pure data; each one's act (its model and moves) is next to this, what they do is in
## ../rules/item_round.gd. They aren't the game's kind: no briefcase, no ids, only the two in front of each player
## (../table/things.gd).
extends RefCounted

const PEEPHOLE := "peephole"
const RABBITS_FOOT := "rabbits_foot"
const PLIERS := "pliers"

const WHOSE := "Pick someone else's cup."
const THEIR_LAST := "It's their last die."
const NEEDS_THEM_ALL := "That bid needs every die on the table."

## "at": whose cup it's for.
const YOURS := "yours"
const THEIRS := "theirs" # you pick someone

## "stirs": other dice are under that cup afterwards.
const CATALOG := [
	{
		"key": PEEPHOLE, "name": "PEEPHOLE", "at": THEIRS, "stirs": false,
		"description": "SHOWS YOU ONE DIE UNDER SOMEONE'S CUP.\nEVERYONE SEES YOU LOOK, NOT WHAT YOU SAW.",
	},
	{
		"key": RABBITS_FOOT, "name": "RABBIT'S FOOT", "at": YOURS, "stirs": true,
		"description": "SHAKE YOUR CUP AGAIN: ALL NEW DICE.\nWHAT'S BEEN BID STILL STANDS.",
	},
	{
		"key": PLIERS, "name": "PLIERS", "at": THEIRS, "stirs": true,
		"description": "CRUSHES ONE DIE UNDER SOMEONE'S CUP.\nONLY THEY WILL KNOW WHAT IT WAS.",
	},
]


static func keys() -> Array:
	return CATALOG.map(func(item): return item.key)


## {} if there's no such item. The key may be anything: it can come from someone else's machine.
static func spec(key) -> Dictionary:
	for item in CATALOG:
		if key is String and item.key == key:
			return item
	return {}


static func needs_target(key: String) -> bool:
	return spec(key).at == THEIRS


static func stirs(key: String) -> bool:
	return spec(key).stirs


## Why this one is no use there, or "". From what everyone knows: `dice`: how many are under each cup, {socket: how many},
## `standing`: the bid to beat, {} if there's none.
static func refusal(key: String, socket: int, target, dice: Dictionary, standing: Dictionary) -> String:
	if not needs_target(key):
		return ""
	if not target is int or target == socket or dice.get(target, 0) < 1:
		return WHOSE
	if key == PLIERS:
		if dice[target] < 2:
			return THEIR_LAST
		# With one less it couldn't be true any more, and calling it would be free.
		if standing.get("count", 0) >= dice.values().reduce(func(sum, n): return sum + n, 0):
			return NEEDS_THEM_ALL
	return ""
