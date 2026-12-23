## The drink rules of one gamemode: what they're called, what they cost in each preset, and the dials
## that tune them. Each gamemode Last Call supports has one: <gamemode>/rulebook.gd extends this.
##
## A rule config is {enabled: bool, kind: String, count: int}. Who drinks is fixed per rule (see
## `who`), so the referee stays simple; presets only change whether a rule is on and how hard it hits.
extends RefCounted

const Drinks = preload("drinks.gd")

const PRESETS := ["casual", "standard", "degenerate", "sober"]
## The one rule that isn't a drink: in the last round of a longer match, every sip counts this many times.
const MULTIPLIER := "closing_time"

## The rules that fit any table where you play for charges, round after round: losing them, and how a round is won.
## A rulebook starts from these (common()), and may leave some out or put them its own way.
const COMMON := {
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
	"clean_sweep": {
		"title": "CLEAN SWEEP", "who": "others",
		"desc": "Win a round without losing a charge.",
	},
	"by_a_thread": {
		"title": "BY A THREAD", "who": "handout",
		"desc": "Win a round on your last charge: hand out drinks.",
	},
	MULTIPLIER: {
		"title": "CLOSING TIME", "who": "none",
		"desc": "The last round of a match with more than one: every sip counts double.",
	},
}


## Rule ids in display order.
func ids() -> Array:
	return []


## {title: shown in the callout, desc, who: subject = the player the rule is about, others = everyone
## else at the table, everyone = the subject too, handout = the subject hands the drinks out, pot = the subject drinks what everyone
## has put in, none = an announcement,
## each: (pot only) what puts one in,
## needs: (optional) a mutation it's about, with: (optional) {mutation: desc while that's on}}
func info(id: String) -> Dictionary:
	return COMMON[id]


## The new items dealt at this table (keys in bar/items.gd), for the menu.
func items() -> Array:
	return []


## {rule: config}. Unknown names are Standard.
func preset(name: String) -> Dictionary:
	match name:
		"casual": return casual()
		"degenerate": return degenerate()
		"sober": return watered(standard())
	return standard()


## The default: every rule in ids(), and what it costs.
func standard() -> Dictionary:
	return {}


## Sips only, a bit under one drink a round.
func casual() -> Dictionary:
	return {}


## Everything on, and it all hits harder.
func degenerate() -> Dictionary:
	return {}


## Percentages that tune the rules: [{id, title (with a %d), help, default, steps}].
func dials() -> Array:
	return []


# --- What presets are made of ---------------------------------------------------------------------------

## Standard's numbers for COMMON.
func common() -> Dictionary:
	return {
		"flatline": rule(true, Drinks.SHOT, 1),
		"last_rites": rule(false, Drinks.SIP, 1),
		"took_a_live": rule(false, Drinks.SIP, 1),
		"first_blood": rule(false, Drinks.SIP, 1),
		"clean_sweep": rule(true, Drinks.SIP, 2),
		"by_a_thread": rule(true, Drinks.SIP, 2),
		MULTIPLIER: rule(false, Drinks.SIP, 2), # count = the sip multiplier
	}


## Standard, turned down to Casual as far as COMMON goes: sips only, no shot for dying either.
func eased(r: Dictionary) -> Dictionary:
	r.flatline = rule(true, Drinks.SIP, 3)
	r.clean_sweep.count = 1
	r.by_a_thread.count = 1
	return r


## Standard, turned up to Degenerate: everything on, and it all hits harder. The big ones cost a whole
## drink.
func pushed(r: Dictionary) -> Dictionary:
	for id in r:
		r[id].enabled = true
		if r[id].kind == Drinks.SIP and id != MULTIPLIER:
			r[id].count += 1
	r.flatline = rule(true, Drinks.CHUG)
	return r


static func rule(enabled: bool, kind: String, count: int = 1) -> Dictionary:
	return {"enabled": enabled, "kind": kind, "count": count}


## The same rules with water. For the designated driver's whole table.
static func watered(config: Dictionary) -> Dictionary:
	for id in config:
		if id == MULTIPLIER:
			continue
		var c: Dictionary = config[id]
		c.count = 1 if c.kind in [Drinks.SHOT, Drinks.CHUG, Drinks.FINISH] else c.count
		c.kind = Drinks.WATER
	return config


## The rules that apply with these mutations in play.
func ids_with(mutations: Array) -> Array:
	return ids().filter(func(id): return not info(id).has("needs") or info(id).needs in mutations)


func describe(id: String, mutations: Array) -> String:
	var special: Dictionary = info(id).get("with", {})
	for m in mutations:
		if special.has(m):
			return special[m]
	return info(id).desc


## A preset with per-rule overrides applied on top ({id: {enabled?, kind?, count?}}).
## Unknown ids, unknown kinds and bad counts are ignored so a hand-edited settings file can't
## break a match.
func build(preset_name: String, overrides: Dictionary = {}) -> Dictionary:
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
func overrides_between(preset_name: String, config: Dictionary) -> Dictionary:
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
