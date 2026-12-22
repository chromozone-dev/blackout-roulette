extends "res://tests/test_case.gd"

const Settings = preload("res://mod/game/settings.gd")
const RulesMenu = preload("res://mod/game/rules_menu.gd")
const Rules = preload("res://mod/core/rules.gd")


func _menu(s) -> RulesMenu:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_editor(s)
	return m


func _button(m: RulesMenu, row_title: String, index: int) -> Button:
	for row in m._mutes.get_children() + m._rules.get_children() + m._calls.get_children():
		if row.is_queued_for_deletion():
			continue
		var labels: Array = row.find_children("*", "Label", true, false)
		if labels.any(func(l): return l.text == row_title):
			return row.find_children("*", "Button", true, false)[index]
	return null


func test_buttons_change_rules_and_save() -> void:
	var s := Settings.new()
	var m := _menu(s)
	_button(m, "MISFIRE", 0).pressed.emit() # ON/OFF
	eq(s.overrides, {"misfire": {"enabled": true}}, "misfire switched on")
	_button(m, "FLATLINE", 1).pressed.emit() # SHOT -> CHUG
	eq(s.overrides.get("flatline"), {"kind": "chug"}, "flatline is a chug")
	_button(m, "HUBRIS", 3).pressed.emit() # +
	eq(s.rules().hubris.count, 2, "hubris is 2 sips")
	eq(s.label(), "standard (tweaked)", "label says tweaked")
	m._step_preset(1)
	eq([s.preset, s.overrides], ["degenerate", {}], "a new preset starts clean")
	m.free()


func test_view_is_read_only() -> void:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_view(Rules.standard(), 0.5, "standard", [], ["last_call"])
	var buttons: Array = [m._mutes, m._rules, m._calls].map(func(box): return box.find_children("*", "Button", true, false)).reduce(func(a, b): return a + b)
	var pages: Array = buttons.filter(func(b): return b.text in ["<", ">"])
	ok(buttons.size() > 20 and buttons.all(func(b): return b.disabled or b in pages), "every rule button is disabled")
	eq(pages.size(), 2, "but its pages turn")
	pages[1].pressed.emit()
	eq(m._page, 1, "to the second")
	m.free()


func test_mutations_switch_and_save() -> void:
	var s := Settings.new()
	var m := _menu(s)
	ok(_button(m, "BOTH BARRELS", 0) == null, "the Double Barrel rule is hidden without it")
	m._toggle_mutation("double_barrel")
	eq(s.mutations, ["last_call", "double_barrel"], "both on")
	ok(_button(m, "BOTH BARRELS", 0) != null, "and its rule shows up")
	_button(m, "RECOMMENDED MATCH SETTINGS", 0).pressed.emit()
	ok(not s.recommended_settings, "recommended settings off")
	m._toggle_mutation("last_call")
	ok(_button(m, "BRAVE BLANK", 0) == null and not m._rules.visible, "no drinks to set without Last Call")
	m.free()


func test_a_match_without_last_call_shows_no_drinks() -> void:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_view({}, 0.5, "", [], ["double_barrel"])
	eq(m._title.text, "THIS MATCH", "no preset to name")
	ok(_button(m, "MOONSHINE", 0) == null, "no items either")
	m.free()


func test_item_switches_save() -> void:
	var s := Settings.new()
	var m := _menu(s)
	_button(m, "LIQUID COURAGE", 0).pressed.emit() # first match: the item row, above the drinks
	eq(s.disabled_items, ["liquid_courage"], "switched off")
	ok(not s.item_enabled("liquid_courage"), "off")
	_button(m, "LIQUID COURAGE", 0).pressed.emit()
	eq(s.disabled_items, [], "back on")
	m.free()
