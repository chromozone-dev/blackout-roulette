## Last Call in Buckshot Roulette: the drink rules (rulebook.gd), with the numbers behind each preset.
extends "../bar/bar_rulebook.gd"

const ORDER := [
	"brave_blank", "hubris", "cold_feet", "misfire", "bottoms_up", "moonshine", "liquid_courage",
	"round_on_the_house", "pour_one_out", "flatline", "last_orders",
	"last_rites", "took_a_live", "first_blood", "kill_shot", "sawed_off", "wasted_saw",
	"smokers_cough", "self_own", "pickpocket", "jammed", "reversal", "prophecy", "untouchable",
	"clean_sweep", "by_a_thread", "both_barrels", "closing_time",
]

const INFO := {
	"brave_blank": {
		"title": "BRAVE BLANK", "who": "others",
		"desc": "Shoot yourself at even odds or worse, without checking the shell, and hit a blank.",
	},
	"hubris": {
		"title": "HUBRIS", "who": "subject",
		"desc": "Shoot yourself at even odds or worse, without checking the shell, and take a live.",
	},
	"cold_feet": {
		"title": "COLD FEET", "who": "subject",
		"desc": "Shoot someone else when a blank was more likely, without checking the shell.",
	},
	"misfire": {
		"title": "MISFIRE", "who": "subject",
		"desc": "Shoot someone else with a blank.",
	},
	"bottoms_up": {
		"title": "BOTTOMS UP", "who": "subject",
		"desc": "Use a beer (stolen ones too).",
	},
	"kill_shot": {
		"title": "KILL SHOT", "who": "handout",
		"desc": "Take someone's last charge: hand out drinks.",
	},
	"sawed_off": {
		"title": "SAWED OFF", "who": "subject",
		"desc": "Get hit by a sawed-off live round from someone else.",
	},
	"wasted_saw": {
		"title": "WASTED SAW", "who": "subject",
		"desc": "Saw off the barrel, then fire a blank.",
	},
	"jammed": {
		"title": "JAMMED", "who": "subject",
		"desc": "Get jammed. Sip while you sit out.",
	},
	"reversal": {
		"title": "REVERSAL", "who": "subject",
		"desc": "You were up next when someone used the remote.",
	},
	"prophecy": {
		"title": "PROPHECY", "who": "subject",
		"desc": "Pull the trigger on a shell someone else's burner phone already revealed.",
	},
	"untouchable": {
		"title": "UNTOUCHABLE", "who": "handout",
		"desc": "Shoot yourself with three blanks in a row: hand out drinks.",
	},
	"both_barrels": {
		"title": "BOTH BARRELS", "who": "subject",
		"desc": "Fire both barrels at once (Double Barrel only, once a round).",
		"needs": "double_barrel",
	},
}

const DIALS := [{
	"id": "brave_blank_threshold", "title": "BRAVE BLANK FROM: %d%%", "default": 0.5,
	"steps": [0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8],
	"help": "Brave Blank and Hubris need the odds of a live to be at least this. Cold Feet is the mirror: a blank above it.",
}]


func ids() -> Array:
	return ORDER


func info(id: String) -> Dictionary:
	return INFO[id] if INFO.has(id) else super(id)


func dials() -> Array:
	return DIALS


## The default, balanced around one to one and a half drinks (12 sips each) and about one shot per player per game of three
## rounds: four players, three charges, new items on. Moonshine is the big gamble.
## After changing a number here, check the average with tools/balance.ps1.
func standard() -> Dictionary:
	var r := common()
	r.merge({
		"brave_blank": rule(true, Drinks.SIP, 1),
		"hubris": rule(true, Drinks.SIP, 1),
		"cold_feet": rule(true, Drinks.SIP, 1),
		"misfire": rule(false, Drinks.SIP, 1),
		"bottoms_up": rule(true, Drinks.SIP, 2),
		"kill_shot": rule(true, Drinks.SIP, 1),
		"sawed_off": rule(false, Drinks.SIP, 1),
		"wasted_saw": rule(true, Drinks.SIP, 1),
		"jammed": rule(false, Drinks.SIP, 1),
		"reversal": rule(false, Drinks.SIP, 1),
		"prophecy": rule(false, Drinks.SIP, 1),
		"untouchable": rule(true, Drinks.SIP, 1),
		"both_barrels": rule(true, Drinks.SIP, 4),
	})
	return r


func casual() -> Dictionary:
	var r := eased(standard())
	r.hubris.enabled = false
	r.cold_feet.enabled = false
	r.kill_shot.enabled = false
	r.bottoms_up.count = 1
	r.wasted_saw.enabled = false
	r.both_barrels.count = 2
	return r


func degenerate() -> Dictionary:
	var r := pushed(standard())
	r.bottoms_up = rule(true, Drinks.CHUG)
	return r
