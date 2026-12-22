## Mutations: changes to the game the host switches on or off, one by one (F1 in the lobby).
## Each stands on its own, so any mix works: Last Call without Double Barrel, the other way
## round, both, or neither.
##
## A mutation can bring:
##   everyone      every player needs the mod, or it stays off for the match (core/lobby.gd)
##   recommended   match settings that suit it. They only fill in what the host left alone in the
##                 game's own match customization: anything set there by hand wins.
##   without       item ids that make no sense with it, left out of the briefcase
extends RefCounted

const LAST_CALL := "last_call"
const DOUBLE_BARREL := "double_barrel"
const ORDER := [LAST_CALL, DOUBLE_BARREL]

const PHONE := 6

const CATALOG := {
	LAST_CALL: {
		"title": "LAST CALL", "default": true, "everyone": false,
		"about": "The drinking game: the table calls who drinks and keeps the tab. Brings the new drinks to the briefcase.",
	},
	DOUBLE_BARREL: {
		"title": "DOUBLE BARREL", "default": false, "everyone": true,
		"about": "Two shells a load: one live, one blank. Pick the barrel. Fast rounds. Every player needs the mod.",
		# items: per load, for the game's four repeating loads.
		"recommended": {"charges": 2, "items": [2, 0, 2, 0]},
		"without": [PHONE], # it has nothing to say with two shells or fewer
	},
}


static func defaults() -> Array:
	return ORDER.filter(func(id): return CATALOG[id].default)


## Known ids only, once each, in display order (settings files and packets can hold anything).
static func clean(ids) -> Array:
	return ORDER.filter(func(id): return id in ids) if ids is Array else defaults()


static func title(id: String) -> String:
	return String(CATALOG[id].title) if CATALOG.has(id) else id.to_upper()


static func titles(ids: Array) -> String:
	return " + ".join(ids.map(func(id): return title(id)))


## What the host's list comes to at the table: a mutation everyone needs is off unless everyone
## has the mod.
static func in_play(wanted: Array, everyone_has_mod: bool) -> Array:
	return clean(wanted).filter(func(id): return everyone_has_mod or not CATALOG[id].everyone)


## The game's match customization with these mutations' needs filled in, as a copy. -1 is the
## game's "random", which is what every setting is until the host changes it.
static func apply_match_settings(customization: Dictionary, ids: Array, recommended: bool) -> Dictionary:
	var out := customization.duplicate(true)
	for id in clean(ids):
		var m: Dictionary = CATALOG[id]
		for round_props in out.get("round_property_array", []):
			for ip in round_props.get("item_properties", []):
				if int(ip.item_id) in m.get("without", []):
					ip.is_ingame = false
			if not recommended or not m.has("recommended"):
				continue
			if int(round_props.get("starting_health", -1)) == -1:
				round_props.starting_health = int(m.recommended.charges)
			for shell_load in round_props.get("shell_load_properties", []):
				if int(shell_load.get("number_of_items", -1)) == -1:
					shell_load.number_of_items = int(m.recommended.items[int(shell_load.sequence_index) % 4])
	return out


## What "recommended settings" fills in, for the menu ("" if nothing).
static func recommended_text(id: String) -> String:
	if id == DOUBLE_BARREL:
		return "%d charges and %d items every other load" % [CATALOG[id].recommended.charges, CATALOG[id].recommended.items.max()]
	return ""
