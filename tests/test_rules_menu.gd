extends "res://tests/test_case.gd"

const Settings = preload("res://mod/game/settings.gd")
const RulesMenu = preload("res://mod/game/rules_menu.gd")


func _menu(s) -> RulesMenu:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_editor(s)
	return m


func _button(m: RulesMenu, row_title: String, index: int) -> Button:
	for row in m._list.get_children():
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
	m._next_preset()
	eq([s.preset, s.overrides], ["degenerate", {}], "a new preset starts clean")
	m.free()


func test_view_is_read_only() -> void:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_view(preload("res://mod/core/rules.gd").standard(), 0.5, "standard")
	var buttons: Array = m._list.find_children("*", "Button", true, false)
	ok(not buttons.is_empty() and buttons.all(func(b): return b.disabled), "every rule button is disabled")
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
