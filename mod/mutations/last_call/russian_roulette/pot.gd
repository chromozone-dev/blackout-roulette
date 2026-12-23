## The pot: every click puts a drink in, and whoever gets the live drinks it. If a load ends without a
## bang, it stays for the next. The host's referee keeps one, and so does everyone's screen. Pure logic.
extends RefCounted

const Drinks = preload("../drinks.gd")
const Rulebook = preload("../rulebook.gd")
const RULE := "the_pot"

var clicks := 0
var _round := -1
var _times := 1 # Closing Time


## `rules`: the ones in play (rulebook.gd).
func hear(event: Dictionary, rules: Dictionary) -> void:
	match event.type:
		"load":
			if int(event.round_index) != _round:
				_round = int(event.round_index)
				clicks = 0
				var closing: Dictionary = rules.get(Rulebook.MULTIPLIER, {})
				_times = int(closing.count) if event.final_round and closing.get("enabled", false) else 1
		"shot":
			clicks = 0 if event.shell == "live" else clicks + 1


## What's in it: how many sips. Anything bigger than a sip is one drink, however many clicks.
func count(rule: Dictionary) -> int:
	if clicks == 0:
		return 0
	return clicks * int(rule.count) * _times if rule.kind in [Drinks.SIP, Drinks.WATER] else int(rule.count)
