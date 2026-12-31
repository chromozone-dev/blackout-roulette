extends "res://tests/test_case.gd"
## Recommended match settings: what they are (sdk/match_settings.gd), and keeping them in the lobby (ui/lobby_settings.gd).

const Catalog = preload("res://mod/catalog.gd")
const LobbySettings = preload("res://mod/ui/lobby_settings.gd")
const MatchSettings = preload("res://mod/sdk/match_settings.gd")
const Settings = preload("res://mod/settings.gd")

const PHONE := 6


## The game's own default, as far as it matters here.
func custom(charges := -1, items := -1) -> Dictionary:
	var rounds := []
	for r in 3:
		var loads := []
		for i in 4:
			loads.append({"sequence_index": i, "number_of_blanks": -1, "number_of_lives": -1, "number_of_items": items})
		rounds.append({"round_index": r, "starting_health": charges, "shell_load_properties": loads,
			"item_properties": [{"item_id": 2, "max_per_player": 2, "max_on_table": 32, "is_ingame": true}, {"item_id": PHONE, "max_per_player": 8, "max_on_table": 32, "is_ingame": true}]})
	return {"number_of_rounds": 3, "skipping_intro": false, "round_property_array": rounds}


## [charges, items per load, is the phone in], and the same in every round.
func read(c: Dictionary) -> Array:
	var each: Array = c.round_property_array.map(func(r): return [r.starting_health, r.shell_load_properties.map(func(l): return l.number_of_items), r.item_properties[1].is_ingame])
	ok(each.all(func(r): return r == each[0]), "every round alike: %s" % [each])
	return each[0]


const FEW := {"charges": 2, "items": [2, 0, 2, 0], "without": [PHONE]}
const NONE := [-1, -1, -1, -1]


func test_whoever_comes_last_decides() -> void:
	var both := MatchSettings.together([{"charges": 3, "items": [2, 2, 2, 2], "without": [1]}, {"supply": {7: 1}}, FEW])
	eq([both.charges, both.items, both.without], [2, [2, 0, 2, 0], [1, PHONE]])
	eq(MatchSettings.together([{}, {}]), {"without": []}, "nothing asked for")


func test_how_the_menu_puts_it() -> void:
	eq(MatchSettings.words({"charges": 1, "items": [0, 0, 0, 0], "rounds": 1}), "1 CHARGE, NO ITEMS, 1 ROUND")
	eq(MatchSettings.words({"charges": 3, "items": [2, 2, 2, 2]}), "3 CHARGES, 2 ITEMS A LOAD")
	eq(MatchSettings.words(FEW), "2 CHARGES, ITEMS A LOAD: 2-0-2-0")
	eq(MatchSettings.words(MatchSettings.together([{}])), "")


## Every gamemode sets the charges and the items: the host's leftovers from another one would spoil it.
func test_every_gamemode_says_what_it_needs() -> void:
	for mode in Catalog.MODES:
		var wanted := MatchSettings.together(Catalog.needs(mode, Catalog.MUTATIONS.keys(), 4))
		ok(int(wanted.get("charges", 0)) in range(1, 7) and wanted.get("items", []).size() == 4, "%s: %s" % [mode, wanted])
	eq(MatchSettings.together(Catalog.needs("liars_dice", [], 3)).charges, 3, "it can depend on how many play")
	eq(MatchSettings.together(Catalog.needs("buckshot", ["last_call", "double_barrel"], 4)).charges, 2, "a mutation knows better than its gamemode")


func test_they_go_into_every_round() -> void:
	var before := custom()
	var out := MatchSettings.new().put(before, {"charges": 2, "items": [2, 0, 2, 0], "rounds": 1, "without": [PHONE]}, true)
	eq(read(out), [2, [2, 0, 2, 0], false])
	eq(out.number_of_rounds, 1)
	eq(before, custom(), "the one it came from isn't touched")
	out.round_property_array[0].starting_health = 5
	eq(out.round_property_array[1].starting_health, 2, "and rounds don't share anything")


## The bug: whoever had set anything once got nothing.
func test_what_was_there_doesnt_matter() -> void:
	eq(read(MatchSettings.new().put(custom(3, 2), FEW, true)), [2, [2, 0, 2, 0], false])


func test_what_the_host_changes_afterwards_counts() -> void:
	var s := MatchSettings.new()
	var c := s.put(custom(), FEW, true)
	for r in c.round_property_array:
		r.starting_health = 5
		r.shell_load_properties[1].number_of_items = 4
	var more := FEW.duplicate()
	more.charges = 3
	more.items = [1, 1, 1, 1]
	c = s.put(c, more, false) # someone joined
	eq(read(c), [5, [1, 4, 1, 1], false], "the rest goes along")
	c = s.put(c, {"charges": 1, "items": [0, 0, 0, 0]}, true)
	eq(read(c), [1, [0, 0, 0, 0], true], "until they pick something else to play")


func test_switched_off_everything_is_back() -> void:
	var s := MatchSettings.new()
	var c := s.put(custom(3, 2), FEW, true)
	c = s.put(c, {"charges": 1, "items": [0, 0, 0, 0]}, true)
	eq(s.put(c, {}, true), custom(3, 2), "as it was before any of them")
	c = s.put(custom(), FEW, true)
	for r in c.round_property_array:
		r.starting_health = 6
	eq(read(s.put(c, {}, true)), [6, NONE, true], "less what they set themselves")


func test_a_match_without_a_lobby() -> void:
	eq(read(MatchSettings.ready(custom(5), FEW, true)), [5, [2, 0, 2, 0], false], "what's random is filled in")
	eq(read(MatchSettings.ready(custom(), FEW, false)), [-1, NONE, false], "or not, but what makes no sense is out")
	eq(MatchSettings.ready(custom(), {"without": []}, true), custom())
	for odd in [{}, {"number_of_rounds": 2}, {"round_property_array": [{}]}]: # after a game update
		ok(MatchSettings.ready(odd, FEW, true) is Dictionary and MatchSettings.new().put(odd, FEW, true) is Dictionary, str(odd))


# --- In the lobby ----------------------------------------------------------------------------------------------------------

class Screen:
	extends RefCounted
	var visible := false


class LobbyUi:
	extends RefCounted
	var ui_parent_match_customization := Screen.new()


## The game's: what it does when the host saves that screen.
class Manager:
	extends RefCounted
	var lobby_ui := LobbyUi.new()
	var default_customization_dictionary := {}
	var told := 0
	func CheckMatchCustomizationDifferences() -> void: told += 1


class Vars:
	extends RefCounted
	var stashed_match_customization_dictionary := {}


class Mod:
	extends RefCounted
	var said := []
	func log_line(msg: String) -> void: said.append(msg)


func test_the_lobby_keeps_up_with_the_host() -> void:
	var lobby := LobbySettings.new()
	lobby.mod = Mod.new()
	var manager := Manager.new()
	manager.default_customization_dictionary = custom()
	var settings := Settings.new()
	var vars := Vars.new()
	var charges := func(): return read(vars.stashed_match_customization_dictionary)[0]
	settings.mode = "liars_dice"
	settings.mutations = ["last_call"]
	for i in 3:
		lobby.keep(manager, settings, 1, vars)
	eq([charges.call(), manager.told], [2, 1], "once, and the game's told")
	ok(settings.in_the_lobby, "so there's nothing to fill in when the match starts")
	eq(manager.default_customization_dictionary, custom(), "the game's default stays the default")
	lobby.keep(manager, settings, 3, vars)
	eq([charges.call(), manager.told], [3, 2], "three players")
	settings.toggle_mutation("last_call")
	settings.mode = "buckshot"
	manager.lobby_ui.ui_parent_match_customization.visible = true
	lobby.keep(manager, settings, 3, vars)
	eq(manager.told, 2, "not while they're on that screen")
	manager.lobby_ui.ui_parent_match_customization.visible = false
	settings.toggle_mutation("double_barrel")
	lobby.keep(manager, settings, 3, vars)
	eq(read(vars.stashed_match_customization_dictionary), [2, [2, 0, 2, 0], false])
	settings.recommended_settings = false
	lobby.keep(manager, settings, 3, vars)
	eq(vars.stashed_match_customization_dictionary, custom(), "switched off: as if nothing had happened")
	ok(not settings.in_the_lobby and manager.told == 4)
	lobby.free()
