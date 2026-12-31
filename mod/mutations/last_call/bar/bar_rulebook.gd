## The drink rules that are the same at any table with the gun, whatever gun it is: our drinks and the
## game's items, on top of Last Call's own about charges and rounds (../rulebook.gd). A gamemode's
## rulebook extends this: it adds its own rules, and may put any of these its own way.
extends "../rulebook.gd"

const Items = preload("items.gd")

const WITH_ITEMS := {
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
}


func info(id: String) -> Dictionary:
	return WITH_ITEMS[id] if WITH_ITEMS.has(id) else super(id)


func items() -> Array:
	return Items.ORDER


func common() -> Dictionary:
	var r := super()
	r.merge({
		"moonshine": rule(true, Drinks.SHOT, 1),
		"liquid_courage": rule(true, Drinks.SIP, 2),
		"round_on_the_house": rule(true, Drinks.SIP, 1),
		"pour_one_out": rule(true, Drinks.SIP, 1),
		"smokers_cough": rule(false, Drinks.SIP, 1),
		"self_own": rule(true, Drinks.SIP, 3),
		"pickpocket": rule(false, Drinks.SIP, 1),
	})
	return r


func eased(r: Dictionary) -> Dictionary:
	super(r)
	r.moonshine = rule(true, Drinks.SIP, 2)
	r.liquid_courage.count = 1
	if r.has("self_own"): # not at every table
		r.self_own.count = 1
	return r


func pushed(r: Dictionary) -> Dictionary:
	super(r)
	r.liquid_courage = rule(true, Drinks.SHOT, 1)
	if r.has("self_own"):
		r.self_own = rule(true, Drinks.CHUG)
	return r
