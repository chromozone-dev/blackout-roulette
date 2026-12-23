## The pot in Liar's Deck: every play puts a drink in, but everyone's first of a hand is free (there are so many that it
## would be most of what anyone drinks). Whoever gets a gun to their head for it drinks it: after Master that's only
## known once they've been picked. If a hand is called off, it stays for the next.
extends "../pot.gd"

const Hand = preload("../../../modes/liars_deck/rules/hand.gd")

var _played := {} # socket -> true: they've had their free one


func hear(event: Dictionary, rules: Dictionary) -> void:
	super(event, rules)
	match event.type:
		"hand": _played = {}
		"play":
			inside += int(_played.has(event.player))
			_played[event.player] = true
		"call":
			if event.verdict != Hand.MASTER:
				inside = 0
		"shots": inside = 0
