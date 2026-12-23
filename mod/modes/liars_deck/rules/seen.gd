## What one player knows: their own cards and what everyone has heard, for the screen. Built from round.gd's events (see
## there), which is all a player's machine ever gets. Pure logic.
extends RefCounted

const Cards = preload("cards.gd")
const Hand = preload("hand.gd")

var me := -1
var mine: Array = []                # your cards, [] if you're out or watching
var number := 0
var rank := Cards.ACE
var turn := -1                      # -1: nobody's, someone called or the hand's over
var cards := {}                     # socket -> how many, for whoever's in the hand
var plays: Array[Dictionary] = []   # {player, count}
var clicks := {}                    # socket -> how many their gun has had since it was loaded
var called := {}                    # the call that ended it, or {}
var aiming: Array = []              # who still has to pick someone


func _init(socket := -1) -> void:
	me = socket


## `whose_turn` it is after this, `own`: your cards, if these are new ones.
func hear(event: Dictionary, whose_turn: int, own: Array = []) -> void:
	turn = whose_turn
	match event.type:
		"hand":
			number = event.number
			rank = event.rank
			cards = event.cards.duplicate()
			clicks = event.clicks.duplicate()
			mine = own.duplicate()
			plays = []
			called = {}
			aiming = []
		"play":
			plays.append({"player": event.player, "count": event.count})
			cards[event.player] = event.left
			if event.player == me:
				mine = range(mine.size()).filter(func(i): return not i in event.which).map(func(i): return mine[i])
		"call":
			called = event
			aiming = event.shooters.duplicate() if event.aiming else []
		"aimed":
			aiming.erase(event.player)
		"shots":
			for shot in event.shots:
				clicks[shot.shooter] = 0 if shot.live else int(clicks.get(shot.shooter, 0)) + 1
		"left":
			over()


## There's no hand going on any more.
func over() -> void:
	mine = []
	turn = -1
	cards = {}
	plays = []
	called = {}
	aiming = []


func my_turn() -> bool:
	return turn >= 0 and turn == me


func my_shot() -> bool:
	return me in aiming


## The play to believe or not, {} if there's none.
func standing() -> Dictionary:
	return {} if plays.is_empty() else plays[-1]


## Nobody else has cards left.
func must_call() -> bool:
	return not plays.is_empty() and cards.keys().all(func(s): return s == me or cards[s] == 0)


## Who you can shoot at.
func others() -> Array:
	return cards.keys().filter(func(s): return s != me)


## Can these be played together (places in your hand)? The reason if not.
func refusal(which: Array) -> String:
	return Hand.MUST_CALL if must_call() else Hand.why_not(mine, which)
