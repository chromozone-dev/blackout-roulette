## The odds in a cylinder. With so few live rounds in it, hearing about one chamber says something
## about all the others: told the fourth one is live, you know you're safe until then.
extends "../../sdk/gun/shell_tracker.gd"


func p_live(socket: int) -> float:
	var ahead := _heard_ahead(socket)
	if known.has(socket) or ahead.is_empty():
		return super(socket)
	var p := clampf(float(lives - ahead.count(LIVE)) / float(remaining() - ahead.size()), 0.0, 1.0)
	return 1.0 - p if chamber_flips % 2 == 1 else p


## They also know this one if what they heard about the rest leaves nothing to guess.
func is_informed(socket: int) -> bool:
	if known.has(socket):
		return true
	return p_live(socket) in [0.0, 1.0] and lives > 0 and blanks > 0


## What their phone told them about the chambers after this one.
func _heard_ahead(socket: int) -> Array:
	var heard: Dictionary = phone.get(socket, {})
	return heard.keys().filter(func(at): return at > spent).map(func(at): return heard[at])
