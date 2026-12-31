## Buckshot Roulette: the game's own multiplayer, as it is. Mutations do the rest.
extends "../../sdk/gun/gun_mode.gd"

const INFO := {
	"id": "buckshot", "title": "BUCKSHOT ROULETTE", "everyone": false,
	"about": "The game's own multiplayer, with the mutations you switch on.",
}
## Enough to do with your turn, and not so much that every load is a stack of drinks.
const NEEDS := {"charges": 3, "items": [2, 2, 2, 2]}


func needs(_players := 4) -> Dictionary:
	return NEEDS
