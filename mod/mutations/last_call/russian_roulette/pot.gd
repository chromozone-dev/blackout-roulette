## The pot in Russian Roulette: every click puts a drink in, and whoever gets the live drinks it. If a load
## ends without a bang, it stays for the next.
extends "../pot.gd"


func hear(event: Dictionary, rules: Dictionary) -> void:
	super(event, rules)
	if event.type == "shot":
		inside = 0 if event.shell == "live" else inside + 1
