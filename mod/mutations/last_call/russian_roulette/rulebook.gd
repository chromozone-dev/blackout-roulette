## Last Call in Russian Roulette: the drink rules (rulebook.gd), with the numbers behind each preset.
extends "../bar/bar_rulebook.gd"

const Pot = preload("pot.gd")

const ORDER := [
	Pot.RULE, "brave_blank", "short_straw", "untouchable", "silent_witness",
	"moonshine", "liquid_courage", "round_on_the_house", "pour_one_out", "flatline", "last_orders",
	"last_rites", "took_a_live", "first_blood", "self_own", "pickpocket", "reversal", "clean_sweep", "by_a_thread", "closing_time",
]

const INFO := {
	Pot.RULE: {
		"title": "THE POT", "who": "pot", "each": "click",
		"desc": "Whoever gets the live drinks the pot. No bang before the next load? It stays in.",
	},
	"brave_blank": {
		"title": "BRAVE BLANK", "who": "others",
		"desc": "Pull at even odds or worse, without knowing what's coming, and hear a click.",
	},
	"short_straw": {
		"title": "SHORT STRAW", "who": "handout",
		"desc": "Get the live on the very first pull of a load: hand out drinks.",
	},
	"untouchable": {
		"title": "UNTOUCHABLE", "who": "handout",
		"desc": "Six clicks in a row, a whole cylinder's worth: hand out drinks.",
	},
	"silent_witness": {
		"title": "SILENT WITNESS", "who": "subject",
		"desc": "You knew the chamber was live, and it was someone else's turn to find out.",
	},
	"self_own": {
		"title": "SELF-OWN", "who": "subject",
		"desc": "Invert a chamber, then get a live out of it.",
	},
	"reversal": {
		"title": "REVERSAL", "who": "subject",
		"desc": "Someone uses the remote, and the gun comes back to you.",
	},
}

const DIALS := [{
	"id": "brave_blank_threshold", "title": "BRAVE BLANK FROM: %d%%", "default": 0.5,
	"steps": [0.2, 0.25, 0.33, 0.5],
	"help": "Brave Blank needs the odds of a live to be at least this: the 2nd chamber is 20%, the 3rd 25%, the 4th 33%, the 5th 50%.",
}]


func ids() -> Array:
	return ORDER


func info(id: String) -> Dictionary:
	return INFO[id] if INFO.has(id) else super(id)


func dials() -> Array:
	return DIALS


## The default, balanced like Buckshot Roulette's: one to one and a half drinks (12 sips each) and about one shot per player
## per game of three rounds, at four players and two charges with the new items on.
## After changing a number here, check the average with tools/balance.ps1 -Mode russian_roulette.
func standard() -> Dictionary:
	var r := common()
	r.erase("smokers_cough") # no cigarettes here: the drinks take their place
	r.pickpocket.enabled = false # adrenaline turns up all the time with so few kinds of item
	r.merge({
		Pot.RULE: a_sip_every(3),
		"brave_blank": rule(true, Drinks.SIP, 1),
		"short_straw": rule(true, Drinks.SIP, 1),
		"untouchable": rule(true, Drinks.SIP, 1),
		"silent_witness": rule(true, Drinks.SIP, 1),
		"reversal": rule(false, Drinks.SIP, 1),
	})
	return r


func casual() -> Dictionary:
	var r := eased(standard())
	r[Pot.RULE] = a_sip_every(5)
	r.short_straw.enabled = false
	r.untouchable.enabled = false
	r.silent_witness.enabled = false
	return r


func degenerate() -> Dictionary:
	return pushed(standard())
