## What one player knows in a round with items (item_round.gd), for the screen: seen.gd, what they saw through a peephole,
## and how many dice are left under each cup. Pure logic.
extends "seen.gd"

const Items = preload("../items/catalog.gd")

var saw: Array = []  # [{player, value}], in this hand


## Someone uses one. `secret`: what the host has for this player alone, {} for nothing. Returns the die they've lost, 0 if
## they haven't.
func hear_item(event: Dictionary, secret: Dictionary = {}) -> int:
	heard += 1
	dice = event.dice
	if event.item == Items.RABBITS_FOOT:
		saw = saw.filter(func(it): return it.player != event.target)
	if secret.has("saw"):
		saw.append(secret.saw)
	if not secret.has("mine"):
		return 0
	var had := mine
	mine = secret.mine
	return _missing(had, mine) if mine.size() < had.size() else 0


func hear(event: Dictionary, whose_turn: int, own: Array = []) -> void:
	super(event, whose_turn, own)
	if event.type == "hand":
		saw = []


func over() -> void:
	super()
	saw = []


## The first of these that isn't among those.
static func _missing(all: Array, left: Array) -> int:
	var rest := all.duplicate()
	for d in left:
		rest.erase(d)
	return 0 if rest.is_empty() else rest[0]
