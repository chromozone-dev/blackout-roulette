## The pot in Liar's Dice: every raise puts a drink in, and whoever loses the hand drinks it. If a hand is
## called off, it stays for the next.
extends "../pot.gd"


func hear(event: Dictionary, rules: Dictionary) -> void:
	super(event, rules)
	match event.type:
		"bid": inside += int(not event.over.is_empty()) # opening isn't raising
		"call": inside = 0
