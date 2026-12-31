## The match settings that suit a gamemode and what's switched on top of it (their needs(), gun/gun_adapter.gd), and how they get
## into the game's match customization: the dictionary behind CUSTOMIZE MATCH SETTINGS. It remembers what it put there and what
## was there before, so what the host changes afterwards stays theirs. Pure logic: ui/lobby_settings.gd keeps the host's.
extends RefCounted

const RANDOM := -1 # the game's own, which is what everything is until the host changes it

var _put := {}    # "round_property_array/0/starting_health" -> what we made it
var _before := {} # and what it was


## Several needs() as one: whoever comes later has the last word, and what's left out by any of them stays out.
static func together(needs: Array) -> Dictionary:
	var out := {"without": []}
	for need in needs:
		for key in ["charges", "items", "rounds"]:
			if need.has(key):
				out[key] = need[key]
		for id in need.get("without", []):
			if not id in out.without:
				out.without.append(id)
	return out


## For the menu ("" if they ask for nothing).
static func words(wanted: Dictionary) -> String:
	var out := []
	if wanted.has("charges"):
		out.append("%d CHARGE%s" % [wanted.charges, "" if wanted.charges == 1 else "S"])
	if wanted.has("items"):
		var each: Array = wanted.items
		if each.all(func(n): return n == each[0]):
			out.append("NO ITEMS" if each[0] == 0 else "%d ITEM%s A LOAD" % [each[0], "" if each[0] == 1 else "S"])
		else:
			out.append("ITEMS A LOAD: %s" % "-".join(each.map(func(n): return str(n))))
	if wanted.has("rounds"):
		out.append("%d ROUND%s" % [wanted.rounds, "" if wanted.rounds == 1 else "S"])
	return ", ".join(out)


## What it takes in this customization: {where: value}.
static func places(customization: Dictionary, wanted: Dictionary) -> Dictionary:
	var out := {}
	if wanted.has("rounds") and customization.has("number_of_rounds"):
		out["number_of_rounds"] = int(wanted.rounds)
	var rounds: Array = customization.get("round_property_array", [])
	for r in rounds.size():
		var here := "round_property_array/%d/" % r
		if wanted.has("charges"):
			out[here + "starting_health"] = int(wanted.charges)
		if wanted.has("items"):
			var loads: Array = rounds[r].get("shell_load_properties", [])
			for i in loads.size():
				out[here + "shell_load_properties/%d/number_of_items" % i] = int(wanted.items[int(loads[i].sequence_index) % wanted.items.size()])
		var kinds: Array = rounds[r].get("item_properties", [])
		for i in kinds.size():
			if int(kinds[i].item_id) in wanted.get("without", []):
				out[here + "item_properties/%d/is_ingame" % i] = false
	return out


## For a match that's about to start, as a copy: items that make no sense are out in any case, and with `fill` whatever was left
## on random is filled in. That's for a match without a lobby: in one, put() has been there.
static func ready(customization: Dictionary, wanted: Dictionary, fill: bool) -> Dictionary:
	var out := customization.duplicate(true)
	var all := places(out, wanted)
	for where in all:
		var now = _at(out, where)
		if now is bool or (fill and now is int and now == RANDOM):
			_set_at(out, where, all[where])
	return out


## The host's customization with these in it, as a copy; {} takes ours out again. `anew`: the host picked something else to
## play, so all of it counts. If not, only what they haven't touched since goes along.
func put(customization: Dictionary, wanted: Dictionary, anew: bool) -> Dictionary:
	var out := customization.duplicate(true)
	if anew:
		for where in _put:
			if _at(out, where) == _put[where]:
				_set_at(out, where, _before[where])
		_put = {}
		_before = {}
	var all := places(out, wanted)
	for where in all:
		var now = _at(out, where)
		if not anew and _put.has(where) and now != _put[where]:
			continue
		if not _before.has(where):
			_before[where] = now
		_put[where] = all[where]
		_set_at(out, where, all[where])
	return out


static func _at(customization: Dictionary, where: String):
	var here = customization
	for step in where.split("/"):
		if here is Array:
			here = here[int(step)] if int(step) < here.size() else null
		elif here is Dictionary:
			here = here.get(step)
		else:
			return null
	return here


static func _set_at(customization: Dictionary, where: String, value) -> void:
	var path := where.rsplit("/", true, 1)
	var holder = customization if path.size() == 1 else _at(customization, path[0])
	if holder is Dictionary:
		holder[path[-1]] = value
