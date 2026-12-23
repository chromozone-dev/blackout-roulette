## Last Call in Liar's Deck: the drink rules (rulebook.gd), with the numbers behind each preset.
extends "../rulebook.gd"

const Pot = preload("pot.gd")

const ORDER := [
	Pot.RULE, "bald_faced_lie", "lie_detector", "not_today", "bar_fight", "most_wanted", "empty_threat",
	"flatline", "last_rites", "first_blood", "closing_time",
]

const INFO := {
	Pot.RULE: {
		"title": "THE POT", "who": "pot", "each": "play",
		"desc": "Whoever has to pull drinks it. Master: whoever's picked. Chaos: all still in. Your first of a hand is free.",
	},
	"bald_faced_lie": {
		"title": "BALD-FACED LIE", "who": "subject",
		"desc": "Get caught playing two or three cards, and not one of them real (jokers are).",
	},
	"lie_detector": {
		"title": "LIE DETECTOR", "who": "handout",
		"desc": "Catch your second liar in a round: hand out drinks.",
	},
	"not_today": {
		"title": "NOT TODAY", "who": "handout",
		"desc": "Pull your own trigger at bad odds, and hear a click: hand out drinks.",
	},
	"bar_fight": {
		"title": "BAR FIGHT", "who": "everyone",
		"desc": "Chaos gets turned over.",
	},
	"most_wanted": {
		"title": "MOST WANTED", "who": "handout",
		"desc": "Have two or more guns on you after Chaos, and live: hand out drinks.",
	},
	"empty_threat": {
		"title": "EMPTY THREAT", "who": "subject",
		"desc": "Shoot at someone with the Master, and it only clicks.",
	},
	"flatline": {
		"title": "FLATLINE", "who": "subject",
		"desc": "Lose your last charge. If that leaves nobody, the whole table drinks it.",
	},
}

const DIALS := [{
	"id": "not_today_threshold", "title": "NOT TODAY FROM: %d%%", "default": 0.33,
	"steps": [0.2, 0.25, 0.33, 0.5],
	"help": "Not Today needs the odds of a live to be at least this: the 2nd pull of a gun is 20%, the 3rd 25%, the 4th 33%, the 5th 50%.",
}]


func ids() -> Array:
	return ORDER


func info(id: String) -> Dictionary:
	return INFO[id] if INFO.has(id) else super(id)


func dials() -> Array:
	return DIALS


## The default, balanced like the other gamemodes': one to one and a half drinks (12 sips each) per player
## per round, plus a shot for dying, at four players and one charge. After changing a number here, check the
## average with tools/balance.ps1 -Mode liars_deck.
func standard() -> Dictionary:
	var r := common()
	r.erase("took_a_live")  # with one charge each that's Flatline
	r.erase("clean_sweep")  # every winner has all of their one charge left,
	r.erase("by_a_thread")  # and it's always their last
	r.last_rites.enabled = true # whoever's out has minutes to sit through: they get to toast the rest
	r.merge({
		Pot.RULE: rule(true, Drinks.SIP, 1),
		"bald_faced_lie": rule(true, Drinks.SIP, 4),
		"lie_detector": rule(true, Drinks.SIP, 3),
		"not_today": rule(true, Drinks.SIP, 3),
		"bar_fight": rule(true, Drinks.SIP, 2),
		"most_wanted": rule(true, Drinks.SIP, 3),
		"empty_threat": rule(true, Drinks.SIP, 3),
	})
	return r


## The pot alone is most of a drink, so there's little room for what everyone drinks. After Chaos they have the pot anyway.
func casual() -> Dictionary:
	var r := standard()
	r.flatline = rule(true, Drinks.SIP, 3)
	r.last_rites.enabled = false
	r.bar_fight = rule(false, Drinks.SIP, 1)
	for id in ["bald_faced_lie", "lie_detector", "not_today", "most_wanted", "empty_threat"]:
		r[id].count = 1
	return r


func degenerate() -> Dictionary:
	var r := pushed(standard())
	r.bald_faced_lie = rule(true, Drinks.CHUG)
	r.lie_detector = rule(true, Drinks.SHOT, 1)
	return r
