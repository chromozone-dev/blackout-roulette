extends "res://tests/test_case.gd"

const Catalog = preload("res://mod/catalog.gd")
const Settings = preload("res://mod/settings.gd")
const GunMode = preload("res://mod/sdk/gun/gun_mode.gd")
const DoubleBarrel = preload("res://mod/mutations/double_barrel/buckshot/adapter.gd")


func custom(charges: int = -1, items: int = -1) -> Dictionary:
	var loads := []
	for i in 4:
		loads.append({"sequence_index": i, "number_of_blanks": -1, "number_of_lives": -1, "number_of_items": items})
	return {"number_of_rounds": 1, "round_property_array": [{
		"round_index": 0, "starting_health": charges, "shell_load_properties": loads,
		"item_properties": [{"item_id": 2, "is_ingame": true}, {"item_id": 6, "is_ingame": true}],
	}]}


func test_last_call_is_on_by_default() -> void:
	eq(Catalog.defaults(), ["last_call"], "only Last Call")
	eq(Catalog.clean(["double_barrel", "nope", "last_call"]), ["last_call", "double_barrel"], "known ones, in order")
	eq(Catalog.clean([]), [], "none is a choice too")


func test_the_catalog_is_complete() -> void:
	for id in Catalog.MUTATIONS:
		var info := Catalog.info(id)
		eq(info.id, id, "%s says who it is" % id)
		for key in ["title", "about", "default", "everyone"]:
			ok(info.has(key), "%s has %s" % [id, key])
		for mode in Catalog.MUTATIONS[id].ADAPTERS:
			ok(Catalog.MODES.has(mode), "%s supports a gamemode there is: %s" % [id, mode])
	for id in Catalog.MODES:
		eq(Catalog.MODES[id].INFO.id, id, "%s says who it is" % id)
	ok(Catalog.MODES.has(Catalog.DEFAULT_MODE), "there's a mode to play")


func test_recommended_settings_fill_the_gaps() -> void:
	var before := custom()
	var r: Dictionary = GunMode.fill_settings(before, [DoubleBarrel.NEEDS], true).round_property_array[0]
	eq(r.starting_health, 2, "2 charges")
	eq(r.shell_load_properties.map(func(l): return l.number_of_items), [2, 0, 2, 0], "items every other load")
	eq(r.item_properties.map(func(i): return i.is_ingame), [true, false], "no burner phone")
	eq(before.round_property_array[0].starting_health, -1, "the host's own settings aren't touched")
	ok(Catalog.recommended_text("double_barrel", "buckshot") != "", "and the menu says what it fills in")


func test_the_hosts_own_settings_win() -> void:
	var r: Dictionary = GunMode.fill_settings(custom(5, 3), [DoubleBarrel.NEEDS], true).round_property_array[0]
	eq([r.starting_health, r.shell_load_properties[1].number_of_items], [5, 3], "kept")
	r = GunMode.fill_settings(custom(), [DoubleBarrel.NEEDS], false).round_property_array[0]
	eq([r.starting_health, r.shell_load_properties[0].number_of_items], [-1, -1], "recommended settings off: the game's own")
	ok(not r.item_properties[1].is_ingame, "but still no phone")
	eq(GunMode.fill_settings(custom(), [{}], true), custom(), "a mutation with no needs changes nothing")


func test_switching() -> void:
	var s := Settings.new()
	s.toggle_mutation("double_barrel")
	eq(s.mutations, ["last_call", "double_barrel"], "both")
	s.toggle_mutation("last_call")
	eq(s.mutations, ["double_barrel"], "just the gun")


func test_settings_survive_a_save() -> void:
	var s := Settings.new()
	s.mutations = ["double_barrel"]
	s.items = "off"
	s.options.last_call.preset = "casual"
	s.options.last_call.toggle_item("moonshine")
	s.options.last_call.overrides.buckshot = {"misfire": {"enabled": true}}
	s.options.last_call.dials.buckshot.brave_blank_threshold = 0.6
	var again := Settings.new()
	again.read(JSON.parse_string(JSON.stringify(s.write())))
	eq(again.write(), s.write(), "the same")
	eq(again.options.last_call.label("buckshot"), "casual (tweaked)", "rules and all")


## Up to 0.5 everything sat at the top level.
func test_older_settings_still_work() -> void:
	var s := Settings.new()
	s.read({"mutations": ["last_call", "double_barrel"], "recommended_settings": false, "preset": "degenerate",
		"brave_blank_threshold": 0.7, "items": "on", "disabled_items": ["moonshine", "nope"], "rules": {"flatline": {"kind": "sip", "count": 5}}})
	var o = s.options.last_call
	eq([s.mutations, s.recommended_settings, s.items], [["last_call", "double_barrel"], false, "on"], "the shared part")
	eq([o.preset, o.disabled_items, o.dials.buckshot.brave_blank_threshold], ["degenerate", ["moonshine"], 0.7], "Last Call's")
	eq(o.rules("buckshot").flatline, {"enabled": true, "kind": "sip", "count": 5}, "and its rules")


func test_nonsense_in_the_settings_is_ignored() -> void:
	var s := Settings.new()
	var before := s.write()
	s.read({"mutations": "all", "items": 3, "last_call": {"preset": "?", "buckshot": {"brave_blank_threshold": "high", "rules": []}}})
	eq(s.write(), before, "the defaults")
