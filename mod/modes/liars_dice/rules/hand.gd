## One hand: dice shaken under cups, bids going around, until someone calls. Pure logic.
##
## Only the host has one, and it's the only place with everyone's dice. They come out in two ways: own(),
## one player's, and lift(), all of them, once someone has called.
extends RefCounted

const Bids = preload("bids.gd")

const BID := "bid"
const LIAR := "liar"
const SPOT_ON := "spot_on"

const NOT_A_MOVE := "That isn't a move."
const NOTHING_TO_CALL := "There's no bid to call yet."

var on_table := 0
var bids: Array[Dictionary] = [] # {player, count, face}, the last one stands
var over := false                # called: the cups are up
var _cups := {}                  # socket -> dice. SECRET: never pass this on, print it or put it in an event


## `dice`: {socket: how many}.
func _init(dice: Dictionary, rng: RandomNumberGenerator) -> void:
	for s in dice:
		var cup: Array[int] = []
		for i in dice[s]:
			cup.append(rng.randi_range(1, Bids.SIDES))
		cup.sort()
		_cups[s] = cup
		on_table += cup.size()


func own(socket: int) -> Array:
	return _cups.get(socket, []).duplicate()


## The bid to beat, {} if there's none.
func standing() -> Dictionary:
	return {} if bids.is_empty() else bids[-1]


## Why this move can't be made now, or "" if it can. Whose turn it is, and whether spot on is played, is up to the round.
func refusal(move: Dictionary) -> String:
	match move.get("move"):
		BID:
			return Bids.refusal(move.get("count"), move.get("face"), standing(), on_table)
		LIAR, SPOT_ON:
			return NOTHING_TO_CALL if bids.is_empty() else ""
	return NOT_A_MOVE


func bid(player: int, count: int, face: int) -> void:
	bids.append({"player": player, "count": count, "face": face})


## The cups come up: everyone's dice, and how many of them count for the bid that stands.
func lift() -> Dictionary:
	if bids.is_empty():
		return {}
	over = true
	return {"cups": _cups.duplicate(true), "found": count(standing().face)}


## SECRET as well: how many there are under all the cups.
func count(face: int) -> int:
	return _cups.values().reduce(func(sum, cup): return sum + Bids.matching(cup, face), 0)
