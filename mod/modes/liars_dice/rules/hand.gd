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
		_cups[s] = _shaken(dice[s], rng)
		on_table += _cups[s].size()


static func _shaken(count: int, rng: RandomNumberGenerator) -> Array[int]:
	var cup: Array[int] = []
	for i in count:
		cup.append(rng.randi_range(1, Bids.SIDES))
	cup.sort()
	return cup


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


# --- What an item does to it (item_round.gd) ----------------------------------------------------------------

## How many are under each cup now: everyone can count.
func under() -> Dictionary:
	var out := {}
	for s in _cups:
		out[s] = _cups[s].size()
	return out


## SECRET, for one player only: what one of these shows. Not which one: they're sorted, so that would say more.
func peep(socket: int, rng: RandomNumberGenerator) -> int:
	return _cups[socket][rng.randi_range(0, _cups[socket].size() - 1)]


## New ones, as many as they had.
func shake_again(socket: int, rng: RandomNumberGenerator) -> void:
	_cups[socket] = _shaken(_cups[socket].size(), rng)


## One less. What it showed goes with it.
func pull(socket: int, rng: RandomNumberGenerator) -> void:
	_cups[socket].remove_at(rng.randi_range(0, _cups[socket].size() - 1))
	on_table -= 1
