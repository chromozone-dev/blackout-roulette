extends "res://tests/test_case.gd"

const Catalog = preload("res://mod/catalog.gd")
const Settings = preload("res://mod/settings.gd")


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
