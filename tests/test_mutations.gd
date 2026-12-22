extends "res://tests/test_case.gd"

const Mutations = preload("res://mod/core/mutations.gd")
const Settings = preload("res://mod/game/settings.gd")


func custom(charges: int = -1, items: int = -1) -> Dictionary:
	var loads := []
	for i in 4:
		loads.append({"sequence_index": i, "number_of_blanks": -1, "number_of_lives": -1, "number_of_items": items})
	return {"number_of_rounds": 1, "round_property_array": [{
		"round_index": 0, "starting_health": charges, "shell_load_properties": loads,
		"item_properties": [{"item_id": 2, "is_ingame": true}, {"item_id": 6, "is_ingame": true}],
	}]}


func test_last_call_is_on_by_default() -> void:
	eq(Mutations.defaults(), ["last_call"], "only Last Call")
	eq(Mutations.clean(["double_barrel", "nope", "last_call"]), ["last_call", "double_barrel"], "known ones, in order")
	eq(Mutations.clean([]), [], "none is a choice too")


func test_some_need_everyone() -> void:
	eq(Mutations.in_play(["last_call", "double_barrel"], false), ["last_call"], "someone without the mod")
	eq(Mutations.in_play(["double_barrel"], true), ["double_barrel"], "everyone has it")


func test_recommended_settings_fill_the_gaps() -> void:
	var before := custom()
	var r: Dictionary = Mutations.apply_match_settings(before, ["double_barrel"], true).round_property_array[0]
	eq(r.starting_health, 2, "2 charges")
	eq(r.shell_load_properties.map(func(l): return l.number_of_items), [2, 0, 2, 0], "items every other load")
	eq(r.item_properties.map(func(i): return i.is_ingame), [true, false], "no burner phone")
	eq(before.round_property_array[0].starting_health, -1, "the host's own settings aren't touched")


func test_the_hosts_own_settings_win() -> void:
	var r: Dictionary = Mutations.apply_match_settings(custom(5, 3), ["double_barrel"], true).round_property_array[0]
	eq([r.starting_health, r.shell_load_properties[1].number_of_items], [5, 3], "kept")
	r = Mutations.apply_match_settings(custom(), ["double_barrel"], false).round_property_array[0]
	eq([r.starting_health, r.shell_load_properties[0].number_of_items], [-1, -1], "recommended settings off: the game's own")
	ok(not r.item_properties[1].is_ingame, "but still no phone")
	eq(Mutations.apply_match_settings(custom(), ["last_call"], true), custom(), "Last Call changes nothing")


func test_switching() -> void:
	var s := Settings.new()
	s.toggle_mutation("double_barrel")
	eq(s.mutations, ["last_call", "double_barrel"], "both")
	s.toggle_mutation("last_call")
	eq(s.mutations, ["double_barrel"], "just the gun")
