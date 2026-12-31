extends "res://tests/test_case.gd"

const Catalog = preload("res://mod/catalog.gd")
const Settings = preload("res://mod/settings.gd")
const RulesMenu = preload("res://mod/ui/rules_menu.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")


func _menu(s) -> RulesMenu:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.open_editor(s)
	return m


func _button(m: RulesMenu, row_title: String, index: int) -> Button:
	for row in m.mutes.get_children() + m.left.get_children() + m.right.get_children():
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
	eq(s.options.last_call.overrides.buckshot, {"misfire": {"enabled": true}}, "misfire switched on")
	_button(m, "FLATLINE", 1).pressed.emit() # SHOT -> CHUG
	eq(s.options.last_call.overrides.buckshot.get("flatline"), {"kind": "chug"}, "flatline is a chug")
	_button(m, "HUBRIS", 3).pressed.emit() # +
	eq(s.options.last_call.rules("buckshot").hubris.count, 2, "hubris is 2 sips")
	eq(s.options.last_call.label("buckshot"), "standard (tweaked)", "label says tweaked")
	ok(m._reset.visible, "it can be undone")
	_button(m, "PRESET: STANDARD (TWEAKED)", 1).pressed.emit() # >
	eq([s.options.last_call.preset, s.options.last_call.overrides.buckshot], ["degenerate", {}], "a new preset starts clean")
	m.free()


func test_view_is_read_only() -> void:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.show_match("buckshot", {"last_call": {"label": "standard", "rules": Rules.new().standard()}})
	eq(m.title.text, "THIS MATCH: STANDARD", "says whose rules")
	var buttons: Array = [m.mutes, m.left, m.right].map(func(box): return box.find_children("*", "Button", true, false)).reduce(func(a, b): return a + b)
	var pages: Array = buttons.filter(func(b): return b.text in ["<", ">"])
	ok(buttons.size() > 20 and buttons.all(func(b): return b.disabled or b in pages), "every rule button is disabled")
	eq(pages.size(), 2, "but its pages turn")
	pages[1].pressed.emit()
	eq(m.page_number, 1, "to the second")
	m.free()


func test_mutations_switch_and_save() -> void:
	var s := Settings.new()
	var m := _menu(s)
	ok(_button(m, "BOTH BARRELS", 0) == null, "the Double Barrel rule is hidden without it")
	m.toggle_mutation("double_barrel")
	eq(s.mutations, ["last_call", "double_barrel"], "both on")
	ok(_button(m, "BOTH BARRELS", 0) != null, "and its rule shows up")
	var says := func(what: String) -> bool: return m.mutes.find_children("*", "Label", true, false).any(func(l): return l.text == what and not l.is_queued_for_deletion() and not l.get_parent().is_queued_for_deletion())
	ok(says.call("(2 CHARGES, ITEMS A LOAD: 2-0-2-0)"), "what suits the two of them")
	_button(m, "RECOMMENDED MATCH SETTINGS", 0).pressed.emit()
	ok(not s.recommended_settings, "recommended settings off")
	m.toggle_mutation("last_call")
	ok(_button(m, "BRAVE BLANK", 0) == null and m.left.get_children().all(func(c): return c.is_queued_for_deletion()), "no drinks to set without Last Call")
	m.free()


func test_the_gamemode_is_picked_here() -> void:
	var s := Settings.new()
	var m := _menu(s)
	_button(m, "BUCKSHOT ROULETTE", 1).pressed.emit() # >
	eq(s.mode, "russian_roulette", "the next one")
	ok(_button(m, "RUSSIAN ROULETTE", 0) != null, "and says so")
	ok(_button(m, "DOUBLE BARREL", 0) == null, "without the mutations that aren't for it")
	for i in Catalog.MODES.size() - 1:
		_button(m, Catalog.MODES[s.mode].INFO.title, 1).pressed.emit()
	eq(s.mode, "buckshot", "and round again")
	m.free()


func test_a_match_without_last_call_shows_no_drinks() -> void:
	var m := RulesMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	m.show_match("buckshot", {"double_barrel": {}})
	eq(m.title.text, "THIS MATCH", "no preset to name")
	ok(_button(m, "MOONSHINE", 0) == null, "no items either")
	m.free()


func test_item_switches_save() -> void:
	var s := Settings.new()
	var m := _menu(s)
	_button(m, "LIQUID COURAGE", 0).pressed.emit() # first match: the item row, above the drinks
	eq(s.options.last_call.disabled_items, ["liquid_courage"], "switched off")
	ok(not s.options.last_call.item_enabled("liquid_courage"), "off")
	_button(m, "LIQUID COURAGE", 0).pressed.emit()
	eq(s.options.last_call.disabled_items, [], "back on")
	m.free()
