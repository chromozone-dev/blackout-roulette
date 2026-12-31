## The pot: it fills up while the game goes on, until someone has to drink it. What puts one in, and who
## drinks, is up to the gamemode: <gamemode>/pot.gd extends this. The host's referee keeps one, and so does
## everyone's screen (pot_view.gd), from the same events. Pure logic.
extends RefCounted

const Drinks = preload("drinks.gd")
const Rulebook = preload("rulebook.gd")
const RULE := "the_pot"

var inside := 0 # how many times something went in
var _round := -1
var _times := 1 # Closing Time


## It starts empty each round. `rules`: the ones in play (rulebook.gd).
func hear(event: Dictionary, rules: Dictionary) -> void:
	if event.type != "load" or int(event.round_index) == _round:
		return
	_round = int(event.round_index)
	inside = 0
	var closing: Dictionary = rules.get(Rulebook.MULTIPLIER, {})
	_times = int(closing.count) if event.final_round and closing.get("enabled", false) else 1


## What's in it: how many sips. It may take more than one to fill it by that much (`every`, rulebook.gd). Anything bigger than a
## sip is one drink, however much went in.
func count(rule: Dictionary) -> int:
	var filled := inside / int(rule.get("every", 1))
	if filled == 0:
		return 0
	return filled * int(rule.count) * _times if rule.kind in [Drinks.SIP, Drinks.WATER] else int(rule.count)
