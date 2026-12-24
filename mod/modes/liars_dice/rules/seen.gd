## What one player knows: their own dice and what everyone has heard, for the screen. Built from round.gd's events
## (see there), which is all a player's machine ever gets. Pure logic.
extends RefCounted

const Bids = preload("bids.gd")

var me := -1
var mine: Array = []                # your dice, [] if you're out or watching
var number := 0
var turn := -1                      # -1: nobody's, the hand's over
var dice := {}                      # socket -> how many, for whoever's in the hand
var bids: Array[Dictionary] = []    # {player, count, face}
var called := {}                    # the call that ended it, or {}
var heard := 0                      # how much has happened


func _init(socket := -1) -> void:
	me = socket


## `whose_turn` it is after this, `own`: your dice, if these are new ones.
func hear(event: Dictionary, whose_turn: int, own: Array = []) -> void:
	turn = whose_turn
	heard += 1
	match event.type:
		"hand":
			number = event.number
			dice = event.dice
			mine = own
			bids = []
			called = {}
		"bid":
			bids.append({"player": event.player, "count": event.count, "face": event.face})
		"call":
			called = event
		"left":
			over()


## There's no hand going on any more.
func over() -> void:
	mine = []
	turn = -1
	dice = {}
	bids = []
	called = {}


func my_turn() -> bool:
	return turn >= 0 and turn == me


func on_table() -> int:
	return dice.values().reduce(func(sum, n): return sum + n, 0)


## The bid to beat, {} if there's none.
func standing() -> Dictionary:
	return {} if bids.is_empty() else bids[-1]


## The fewest of this number you can bid, 0 if you can't bid it.
func least(face: int) -> int:
	return Bids.least(face, standing(), on_table())


## Where the choice starts: one more of the same, or the lowest there is. {} if all that's left is to call.
func suggestion() -> Dictionary:
	var face: int = standing().get("face", 2)
	if least(face) > 0:
		return {"count": least(face), "face": face}
	var open := Bids.open(standing(), on_table())
	return {} if open.is_empty() else open[0]
