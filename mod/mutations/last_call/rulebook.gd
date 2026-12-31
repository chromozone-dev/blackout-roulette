## The drink rules of one gamemode: what they're called, what they cost in each preset, and the dials
## that tune them. Each gamemode Last Call supports has one: <gamemode>/rulebook.gd extends this.
##
## A rule config is {enabled: bool, kind: String, count: int}, and for a pot (pot.gd) `every`: how many go in for each time that much. Who drinks is fixed per rule (see
## `who`), so the referee stays simple; presets only change whether a rule is on and how hard it hits.
extends RefCounted

const Drinks = preload("drinks.gd")

const PRESETS := ["casual", "standard", "degenerate", "sober"]
## Losing your last charge costs a round's Flatline, and more when there's no next round.
const FLATLINE := "flatline"
const LAST_ORDERS := "last_orders"
## The one rule that isn't a drink: in the last round of a longer match, every sip counts this many times.
const MULTIPLIER := "closing_time"

## The rules that fit any table where you play for charges, round after round: losing them, and how a round is won.
## A rulebook starts from these (common()), and may leave some out or put them its own way.
const COMMON := {
	FLATLINE: {
		"title": "FLATLINE", "who": "subject",
		"desc": "Lose your last charge.",
	},
	LAST_ORDERS: {
		"title": "LAST ORDERS", "who": "subject",
		"desc": "Lose your last charge in the last round of a match. OFF: that's a Flatline too.",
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
## needs: (optional) a mutation it's about}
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


## Sips only.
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
		FLATLINE: rule(true, Drinks.SIP, 1),
		LAST_ORDERS: rule(true, Drinks.SHOT, 1),
		"last_rites": rule(false, Drinks.SIP, 1),
		"took_a_live": rule(false, Drinks.SIP, 1),
		"first_blood": rule(false, Drinks.SIP, 1),
		"clean_sweep": rule(true, Drinks.SIP, 1),
		"by_a_thread": rule(true, Drinks.SIP, 1),
		MULTIPLIER: rule(false, Drinks.SIP, 2), # count = the sip multiplier
	}


## Standard, turned down to Casual as far as COMMON goes: sips only, no shot for dying either.
func eased(r: Dictionary) -> Dictionary:
	r[LAST_ORDERS] = rule(true, Drinks.SIP, 2)
	return r


## Standard, turned up to Degenerate: it all hits harder, the last round twice as hard, and the big ones cost a whole drink.
## What's off in Standard stays off: with everything on, a game would be ten drinks.
func pushed(r: Dictionary) -> Dictionary:
	for id in r:
		if r[id].kind == Drinks.SIP and id != MULTIPLIER:
			r[id].count += 1
	r[MULTIPLIER].enabled = true
	if r.has(FLATLINE): # not everywhere can you die
		r[FLATLINE] = rule(true, Drinks.SHOT, 1)
		r[LAST_ORDERS] = rule(true, Drinks.CHUG)
	return r


static func rule(enabled: bool, kind: String, count: int = 1) -> Dictionary:
	return {"enabled": enabled, "kind": kind, "count": count}


## A pot: a sip in it for every so many.
static func a_sip_every(many: int) -> Dictionary:
	var r := rule(true, Drinks.SIP, 1)
	r["every"] = many
	return r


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
