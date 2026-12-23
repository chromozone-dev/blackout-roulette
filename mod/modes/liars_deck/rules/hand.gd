## One hand: five cards each and a rank it's about. Everyone plays theirs face down as if they were all that rank, until
## someone doesn't believe it. Pure logic.
##
## Only the host has one, and it's the only place with everyone's cards. They come out in two ways: own(), one player's,
## and turn_over(), the last ones played, once someone has called.
extends RefCounted

const Cards = preload("cards.gd")

const PLAY := "play"
const LIAR := "liar"

## What was turned over.
const TRUE := "true"
const LIE := "lie"
const CHAOS := "chaos"
const MASTER := "master"

const NOT_A_MOVE := "That isn't a move."
const NOTHING_TO_CALL := "Nobody has played yet."
const HOW_MANY := "Play one, two or three cards."
const NOT_YOURS := "You don't have those cards."
const ON_ITS_OWN := "Chaos and Master are only played on their own."
const MUST_CALL := "Nobody else has cards left: call it."

var rank := Cards.ACE
var plays: Array[Dictionary] = [] # {player, count}, the last one stands
var over := false                 # called: the last ones are turned over
var _hands := {}                  # socket -> cards. SECRET, like the next one: never pass them on, print them or put them in an event
var _last: Array = []             # the cards of the last play


func _init(sockets: Array, about: int, rng: RandomNumberGenerator) -> void:
	rank = about
	var deck := Cards.deck()
	for i in range(deck.size() - 1, 0, -1): # not shuffle(): that one isn't ours to seed
		var j := rng.randi_range(0, i)
		var was := deck[i]
		deck[i] = deck[j]
		deck[j] = was
	for s in sockets: # in no order: where a card comes from in someone's hand must say nothing
		_hands[s] = deck.slice(0, Cards.EACH)
		deck = deck.slice(Cards.EACH)


func own(socket: int) -> Array:
	return _hands.get(socket, []).duplicate()


func left(socket: int) -> int:
	return _hands.get(socket, []).size()


## The play to believe or not, {} if there's none.
func standing() -> Dictionary:
	return {} if plays.is_empty() else plays[-1]


## They're the only one with cards.
func must_call(socket: int) -> bool:
	return not plays.is_empty() and _hands.keys().all(func(s): return s == socket or _hands[s].is_empty())


## Why this move can't be made now, or "" if it can. Whose turn it is is up to the round.
func refusal(socket: int, move: Dictionary) -> String:
	match move.get("move"):
		LIAR:
			return NOTHING_TO_CALL if plays.is_empty() else ""
		PLAY:
			return MUST_CALL if must_call(socket) else why_not(_hands.get(socket, []), move.get("cards"))
	return NOT_A_MOVE


## `which`: places in the hand. It comes from someone's machine, so it can be anything.
static func why_not(hand: Array, which) -> String:
	if not which is Array or which.is_empty() or which.size() > Cards.MOST:
		return HOW_MANY
	for i in which:
		if not i is int or i < 0 or i >= hand.size() or which.count(i) > 1:
			return NOT_YOURS
	if which.size() > 1 and which.any(func(i): return hand[i] in Cards.ALONE):
		return ON_ITS_OWN
	return ""


func play(socket: int, which: Array) -> void:
	_last = which.map(func(i): return _hands[socket][i])
	var rest := range(_hands[socket].size()).filter(func(i): return not i in which)
	_hands[socket] = rest.map(func(i): return _hands[socket][i])
	plays.append({"player": socket, "count": which.size()})


## Testing: up someone's sleeve.
func slip(socket: int, card: int, at := 0) -> void:
	_hands[socket][at] = card


## Someone called: the last ones, and what they turned out to be.
func turn_over() -> Dictionary:
	if plays.is_empty():
		return {}
	over = true
	return {"cards": _last.duplicate(), "verdict": verdict(_last, rank)}


static func verdict(cards: Array, about: int) -> String:
	if Cards.CHAOS in cards:
		return CHAOS
	if Cards.MASTER in cards:
		return MASTER
	return TRUE if Cards.matching(cards, about) == cards.size() else LIE


## The next one after `socket` in `seats` who has cards, or -1.
func next_with_cards(socket: int, seats: Array) -> int:
	var at := seats.find(socket)
	for i in range(1, seats.size() + 1):
		var s: int = seats[(at + i) % seats.size()]
		if left(s) > 0:
			return s
	return -1
