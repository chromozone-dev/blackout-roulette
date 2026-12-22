## The rule catalog and the built-in presets.
##
## A rule config is {enabled: bool, kind: String, count: int}. Who drinks is fixed per rule
## (see `who` below) so the referee stays simple; presets only change whether a rule is on
## and how hard it hits.
extends RefCounted

const Drinks = preload("drinks.gd")

## Display order (settings, docs).
const ORDER := [
	"brave_blank", "hubris", "cold_feet", "misfire", "bottoms_up", "moonshine", "liquid_courage",
	"round_on_the_house", "pour_one_out", "flatline",
	"last_rites", "took_a_live", "first_blood", "kill_shot", "sawed_off", "wasted_saw",
	"smokers_cough", "self_own", "pickpocket", "jammed", "reversal", "prophecy", "untouchable",
	"clean_sweep", "by_a_thread", "both_barrels", "closing_time",
]

## title: shown in the callout. who: subject = the player the rule is about, others = everyone
## else at the table, handout = the subject hands the drinks out, none = an announcement.
const INFO := {
	"brave_blank": {
		"title": "BRAVE BLANK", "who": "others",
		"desc": "Shoot yourself when a live is more likely than not, without checking the shell, and hit a blank.",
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
	"clean_sweep": {
		"title": "CLEAN SWEEP", "who": "others",
		"desc": "Win a round without losing a charge.",
	},
	"by_a_thread": {
		"title": "BY A THREAD", "who": "handout",
		"desc": "Win a round on your last charge: hand out drinks.",
	},
	"both_barrels": {
		"title": "BOTH BARRELS", "who": "subject",
		"desc": "Fire both barrels at once (Double Barrel only, once a round).",
	},
	"closing_time": {
		"title": "CLOSING TIME", "who": "none",
		"desc": "The last round of a match with more than one: every sip counts double.",
	},
}

const PRESETS := ["casual", "standard", "degenerate", "sober"]


static func rule(enabled: bool, kind: String, count: int = 1) -> Dictionary:
	return {"enabled": enabled, "kind": kind, "count": count}


## The default, balanced around one to one and a half drinks (12 sips each) per player per round,
## plus a shot for dying: four players, three charges, new items on. Moonshine is the big gamble.
## After changing a number here, check the average with tools/balance.ps1.
static func standard() -> Dictionary:
	return {
		"brave_blank": rule(true, Drinks.SIP, 2),
		"hubris": rule(true, Drinks.SIP, 1),
		"cold_feet": rule(true, Drinks.SIP, 1),
		"misfire": rule(false, Drinks.SIP, 1),
		"bottoms_up": rule(true, Drinks.SIP, 4),
		"moonshine": rule(true, Drinks.SHOT, 1),
		"liquid_courage": rule(true, Drinks.SIP, 4),
		"round_on_the_house": rule(true, Drinks.SIP, 1),
		"pour_one_out": rule(true, Drinks.SIP, 1),
		"flatline": rule(true, Drinks.SHOT, 1),
		"last_rites": rule(false, Drinks.SIP, 1),
		"took_a_live": rule(false, Drinks.SIP, 1),
		"first_blood": rule(false, Drinks.SIP, 1),
		"kill_shot": rule(true, Drinks.SIP, 1),
		"sawed_off": rule(true, Drinks.SIP, 1),
		"wasted_saw": rule(true, Drinks.SIP, 2),
		"smokers_cough": rule(true, Drinks.SIP, 1),
		"self_own": rule(true, Drinks.SIP, 4),
		"pickpocket": rule(true, Drinks.SIP, 1),
		"jammed": rule(true, Drinks.SIP, 1),
		"reversal": rule(true, Drinks.SIP, 1),
		"prophecy": rule(false, Drinks.SIP, 1),
		"untouchable": rule(true, Drinks.SIP, 3),
		"clean_sweep": rule(true, Drinks.SIP, 2),
		"by_a_thread": rule(true, Drinks.SIP, 2),
		"both_barrels": rule(true, Drinks.SIP, 4),
		"closing_time": rule(false, Drinks.SIP, 2), # count = the sip multiplier
	}


## Sips only, a bit under one drink a round. No shot for dying either.
static func casual() -> Dictionary:
	var r := standard()
	r.hubris.enabled = false
	r.brave_blank.count = 1
	r.bottoms_up.count = 2
	r.moonshine = rule(true, Drinks.SIP, 4)
	r.liquid_courage.count = 2
	r.flatline = rule(true, Drinks.SIP, 3)
	r.self_own.count = 2
	r.wasted_saw.count = 1
	r.untouchable.count = 2
	r.clean_sweep.count = 1
	r.by_a_thread.count = 1
	r.both_barrels.count = 2
	return r


## Everything on, and it all hits harder. The items cost a whole drink.
static func degenerate() -> Dictionary:
	var r := standard()
	for id in r:
		r[id].enabled = true
		if r[id].kind == Drinks.SIP and id != "closing_time":
			r[id].count += 1
	r.bottoms_up = rule(true, Drinks.CHUG)
	r.liquid_courage = rule(true, Drinks.SHOT, 1)
	r.flatline = rule(true, Drinks.CHUG)
	r.self_own = rule(true, Drinks.CHUG)
	return r


## Standard rules with water. For the designated driver's whole table.
static func sober() -> Dictionary:
	var r := standard()
	for id in r:
		if id == "closing_time":
			continue
		var c: Dictionary = r[id]
		c.count = 1 if c.kind in [Drinks.SHOT, Drinks.CHUG, Drinks.FINISH] else c.count
		c.kind = Drinks.WATER
	return r


static func preset(name: String) -> Dictionary:
	match name:
		"casual": return casual()
		"degenerate": return degenerate()
		"sober": return sober()
	return standard()


## A preset with per-rule overrides applied on top ({id: {enabled?, kind?, count?}}).
## Unknown ids, unknown kinds and bad counts are ignored so a hand-edited settings file can't
## break a match.
static func build(preset_name: String, overrides: Dictionary = {}) -> Dictionary:
	var r := preset(preset_name)
	for id in overrides:
		if not r.has(id) or not overrides[id] is Dictionary:
			continue
		var o: Dictionary = overrides[id]
		if o.has("enabled") and o.enabled is bool:
			r[id].enabled = o.enabled
		if o.has("kind") and o.kind is String and Drinks.is_valid(o.kind):
			r[id].kind = o.kind
		if o.has("count") and (o.count is int or o.count is float) and int(o.count) >= 1:
			r[id].count = int(o.count)
	return r


## The overrides that turn `preset_name` into `config` (only what differs), for saving what
## the host set in the rules menu.
static func overrides_between(preset_name: String, config: Dictionary) -> Dictionary:
	var base := preset(preset_name)
	var out := {}
	for id in config:
		if not base.has(id):
			continue
		var diff := {}
		for key in ["enabled", "kind", "count"]:
			if config[id].get(key) != base[id].get(key):
				diff[key] = config[id][key]
		if not diff.is_empty():
			out[id] = diff
	return out
