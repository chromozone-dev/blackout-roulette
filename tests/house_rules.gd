## Drink rules for testing the referees: with prices of their own, so that rebalancing a preset doesn't touch these tests.
## What the presets cost has tests of its own (test_rules_and_tab.gd).
extends RefCounted

const Drinks = preload("res://mod/mutations/last_call/drinks.gd")

const SHOTS := ["flatline", "moonshine"]
const SIPS := {
	"brave_blank": 2, "hubris": 1, "cold_feet": 1, "bottoms_up": 4, "liquid_courage": 4, "round_on_the_house": 1, "pour_one_out": 1,
	"kill_shot": 1, "sawed_off": 1, "wasted_saw": 2, "smokers_cough": 1, "self_own": 4, "pickpocket": 1, "jammed": 1, "reversal": 1,
	"untouchable": 3, "clean_sweep": 2, "by_a_thread": 2, "both_barrels": 4, "the_pot": 1, "short_straw": 2, "silent_witness": 1,
	"bullseye": 4, "bald_faced_lie": 4, "lie_detector": 3, "long_shot": 2, "dead_on": 3, "poker_face": 3,
	"not_today": 3, "bar_fight": 2, "most_wanted": 3, "empty_threat": 3,
	# Only with "everything": one more than this.
	"misfire": 1, "prophecy": 1, "last_rites": 1, "took_a_live": 1, "first_blood": 1, "closing_time": 1,
}
const ONLY_THEN := ["misfire", "prophecy", "last_rites", "took_a_live", "first_blood", "closing_time"]


## A rulebook's rules. "usual"; "everything": all of them on, every sip rule a sip more, and a chug for a beer or for dying;
## "sober": the usual, with water. Last Orders is off in all of them, so dying is always a Flatline.
static func of(book, which := "usual", overrides := {}) -> Dictionary:
	var all := which == "everything"
	var out := {}
	for id in book.ids():
		if id in SHOTS:
			out[id] = book.rule(true, Drinks.SHOT, 1)
		elif id != "last_orders":
			out[id] = book.rule(all or not id in ONLY_THEN, Drinks.SIP, SIPS[id] + (1 if all else 0))
	out["last_orders"] = book.rule(false, Drinks.CHUG)
	if all:
		for id in ["flatline", "bottoms_up"]:
			if out.has(id):
				out[id] = book.rule(true, Drinks.CHUG)
	if which == "sober":
		book.watered(out)
	for id in overrides:
		out[id].merge(overrides[id], true)
	return out
