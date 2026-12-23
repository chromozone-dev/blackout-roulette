## The drink rules that are the same at any table with the gun, whatever gun it is: our drinks, the
## game's items, losing your last charge, and how a round is won. A gamemode's rulebook extends this:
## it adds its own rules, and may put any of these its own way.
extends "../rulebook.gd"

const COMMON := {
	"moonshine": {
		"title": "MOONSHINE", "who": "subject",
		"desc": "Drink the moonshine (a Blackout Roulette item), whatever it does to you.",
	},
	"liquid_courage": {
		"title": "LIQUID COURAGE", "who": "subject",
		"desc": "Liquid Courage (a Blackout Roulette item) saves you from a live you fired at yourself: drink instead of losing the charge.",
	},
	"round_on_the_house": {
		"title": "ROUND ON THE HOUSE", "who": "others",
		"desc": "Someone uses Round on the House (a Blackout Roulette item): everyone else drinks.",
	},
	"pour_one_out": {
		"title": "POUR ONE OUT", "who": "subject",
		"desc": "Pour out a drink you don't want (X on your turn). OFF: pouring is free.",
	},
	"flatline": {
		"title": "FLATLINE", "who": "subject",
		"desc": "Lose your last charge.",
	},
	"last_rites": {
		"title": "LAST RITES", "who": "others",
		"desc": "Someone loses their last charge: everyone else drinks to them.",
	},
	"took_a_live": {
		"title": "TOOK A LIVE", "who": "subject",
		"desc": "Get hit by a live round.",
	},
	"first_blood": {
		"title": "FIRST BLOOD", "who": "subject",
		"desc": "Be the first to lose a charge in a round.",
	},
	"smokers_cough": {
		"title": "SMOKER'S COUGH", "who": "subject",
		"desc": "Smoke cigarettes at full health.",
	},
	"self_own": {
		"title": "SELF-OWN", "who": "subject",
		"desc": "Invert a shell, then take it yourself as a live.",
	},
	"pickpocket": {
		"title": "PICKPOCKET", "who": "subject",
		"desc": "Get robbed with adrenaline.",
	},
	"clean_sweep": {
		"title": "CLEAN SWEEP", "who": "others",
		"desc": "Win a round without losing a charge.",
	},
	"by_a_thread": {
		"title": "BY A THREAD", "who": "handout",
		"desc": "Win a round on your last charge: hand out drinks.",
	},
	"closing_time": {
		"title": "CLOSING TIME", "who": "none",
		"desc": "The last round of a match with more than one: every sip counts double.",
	},
}


func info(id: String) -> Dictionary:
	return COMMON[id]


## Standard's numbers for COMMON.
static func common() -> Dictionary:
	return {
		"moonshine": rule(true, Drinks.SHOT, 1),
		"liquid_courage": rule(true, Drinks.SIP, 4),
		"round_on_the_house": rule(true, Drinks.SIP, 1),
		"pour_one_out": rule(true, Drinks.SIP, 1),
		"flatline": rule(true, Drinks.SHOT, 1),
		"last_rites": rule(false, Drinks.SIP, 1),
		"took_a_live": rule(false, Drinks.SIP, 1),
		"first_blood": rule(false, Drinks.SIP, 1),
		"smokers_cough": rule(true, Drinks.SIP, 1),
		"self_own": rule(true, Drinks.SIP, 4),
		"pickpocket": rule(true, Drinks.SIP, 1),
		"clean_sweep": rule(true, Drinks.SIP, 2),
		"by_a_thread": rule(true, Drinks.SIP, 2),
		MULTIPLIER: rule(false, Drinks.SIP, 2), # count = the sip multiplier
	}


## Standard, turned down to Casual as far as COMMON goes: sips only, no shot for dying either.
static func eased(r: Dictionary) -> Dictionary:
	r.moonshine = rule(true, Drinks.SIP, 4)
	r.liquid_courage.count = 2
	r.flatline = rule(true, Drinks.SIP, 3)
	r.self_own.count = 2
	r.clean_sweep.count = 1
	r.by_a_thread.count = 1
	return r


## Standard, turned up to Degenerate: everything on, and it all hits harder. The big ones cost a whole
## drink.
static func pushed(r: Dictionary) -> Dictionary:
	for id in r:
		r[id].enabled = true
		if r[id].kind == Drinks.SIP and id != MULTIPLIER:
			r[id].count += 1
	r.liquid_courage = rule(true, Drinks.SHOT, 1)
	r.flatline = rule(true, Drinks.CHUG)
	r.self_own = rule(true, Drinks.CHUG)
	return r
