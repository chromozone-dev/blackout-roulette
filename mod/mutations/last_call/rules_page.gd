## Last Call's page in the F1 screen (ui/rules_menu.gd): the preset and dials, the new items if the
## gamemode deals any, and what every rule costs. The rules are the gamemode's (rulebook.gd).
extends RefCounted

const Options = preload("options.gd")
const Rulebook = preload("rulebook.gd")
const Drinks = preload("drinks.gd")
const Items = preload("bar/items.gd")
const Roster = preload("../../sdk/roster.gd")

const MAX_COUNT := 10
const PAGE_ROWS := 14
const WHO := {
	"subject": "You drink", "others": "Everyone else drinks", "everyone": "Everyone drinks",
	"handout": "You hand out", "pot": "Every {nth}{each} puts one in", "none": "",
}
const NTH := {2: "second ", 3: "third ", 4: "fourth ", 5: "fifth "}
const ITEMS_TEXT := {
	Roster.AUTO: "IF ALL HAVE THE MOD", Roster.ON: "ALWAYS", Roster.OFF: "NEVER",
}
const ITEMS_HELP := {
	Roster.AUTO: "New items are in the briefcase only when every player has the same Blackout Roulette version.",
	Roster.ON: "New items are always in the briefcase. A player without the mod will break when someone uses one.",
	Roster.OFF: "No new items, ever.",
}
const PRESET_HELP := "Casual: sips only. Standard: your house rules. Degenerate: it all hits harder, and every death is a shot. Sober: water. Picking one resets the drink calls."

var _menu
var _options: Options # while editing
var _book: Rulebook
var _config := {}
var _dials := {}
var _items: Array = [] # keys in the briefcase


func fill(menu) -> void:
	_read(menu)
	_menu.left.add_child(_menu.section("HOUSE RULES"))
	if _menu.editable:
		var tweaked := " (TWEAKED)" if _options.tweaked(_menu.mode) else ""
		_menu.left.add_child(_menu.pick_row("PRESET: " + _options.preset.to_upper() + tweaked, "<>", PRESET_HELP, _step_preset))
	for d in _book.dials():
		_menu.left.add_child(_menu.pick_row(d.title % roundi(float(_dials.get(d.id, d.default)) * 100), "-+", d.help, _step_dial.bind(d)))
	if not _book.items().is_empty():
		_menu.left.add_child(_menu.gap())
		_menu.left.add_child(_menu.section("NEW ITEMS"))
		if _menu.editable:
			var when: String = _menu.settings.items
			_menu.left.add_child(_menu.pick_row("IN GAME: " + ITEMS_TEXT[when], "<>", ITEMS_HELP[when], _step_items))
		for key in _book.items():
			_menu.left.add_child(_item_row(key))

	var ids := _book.ids_with(_menu.mutations).filter(func(id): return _config.has(id))
	_menu.right.add_child(_menu.pager("DRINK CALLS", ids.size(), PAGE_ROWS))
	for i in ids.size():
		var row := _rule_row(ids[i])
		row.visible = _menu.on_page(i, PAGE_ROWS)
		_menu.right.add_child(row)


func title(menu) -> String:
	return String(menu.shared.last_call.get("label", "")).to_upper()


func can_reset(menu) -> bool:
	return menu.settings.options.last_call.tweaked(menu.mode)


func reset(menu) -> void:
	menu.settings.options.last_call.set_rules(menu.mode, menu.settings.options.last_call.book(menu.mode).preset(menu.settings.options.last_call.preset))


func _read(menu) -> void:
	_menu = menu
	_book = Options.book(menu.mode)
	if menu.editable:
		_options = menu.settings.options.last_call
		_config = _options.rules(menu.mode)
		_dials = _options.dials[menu.mode]
		_items = Items.ORDER.filter(_options.item_enabled)
	else:
		var shared: Dictionary = menu.shared.last_call
		_config = shared.get("rules", {})
		_dials = shared.get("dials", {})
		_items = shared.get("items", {}).get("keys", [])


## A new item: in the briefcase or not. Editing, the host's own switch; viewing, whether it's in
## this match.
func _item_row(key: String) -> Control:
	var on := key in _items
	var help := "%s. %s" % [Items.ITEM_HELP[key], "In the briefcase." if on else "Left out."]
	return _menu.check_row(Items.name_of(key), on, help, func():
		_options.toggle_item(key)
		_menu.save())


func _rule_row(id: String) -> Control:
	var c: Dictionary = _config[id]
	var on := bool(c.enabled)
	var multiplier := id == Rulebook.MULTIPLIER
	var row: Control = _menu.check_row(_book.info(id).title, on, _describe(id), _change.bind(id, "enabled", not on))
	var amount := ("x%d" if multiplier else "%d") % int(c.count)
	if not _menu.editable:
		var label := "SIPS " + amount if multiplier else Drinks.label(c.kind, int(c.count))
		row.add_child(_menu.faded(_menu.text(label.to_upper(), _menu.SIZE_ROW), on))
		return row
	if multiplier:
		row.add_child(_menu.faded(_menu.text("SIPS", _menu.SIZE_ROW), on))
	else:
		var kind: Button = _menu.button(String(c.kind).to_upper(), _change.bind(id, "kind", _menu.step_of(Drinks.KINDS, c.kind, 1)))
		kind.custom_minimum_size.x = 58
		row.add_child(_menu.faded(kind, on))
	var box := HBoxContainer.new() # as wide with or without a number, so the kinds line up
	box.custom_minimum_size.x = 72
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_menu.faded(box, on))
	if multiplier or c.kind in Drinks.COUNTED:
		var lo := 2 if multiplier else 1
		var hi := 5 if multiplier else MAX_COUNT
		var n := int(c.count)
		var number: Label = _menu.text(amount, _menu.SIZE_ROW)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(_menu.button("-", _change.bind(id, "count", maxi(lo, n - 1))))
		box.add_child(number)
		box.add_child(_menu.button("+", _change.bind(id, "count", mini(hi, n + 1))))
	return row


func _describe(id: String) -> String:
	var c: Dictionary = _config[id]
	var words: String = _book.info(id).desc
	var who := String(WHO.get(_book.info(id).who, "")).format(_book.info(id)).format({"nth": NTH.get(int(c.get("every", 1)), "")})
	if who != "" and c.enabled:
		words += " %s: %s." % [who, Drinks.label(c.kind, int(c.count))]
	return words


# --- Changes ------------------------------------------------------------------------------------------------

func _change(id: String, key: String, value) -> void:
	_config[id][key] = value
	_options.set_rules(_menu.mode, _config)
	_menu.save()
	_menu.say(_describe(id))


func _step_preset(step: int) -> void:
	_options.set_preset(_menu.step_of(Rulebook.PRESETS, _options.preset, step))
	_menu.save()


func _step_items(step: int) -> void:
	_menu.settings.items = _menu.step_of(Roster.MODES, _menu.settings.items, step)
	_menu.save()
	_menu.say(ITEMS_HELP[_menu.settings.items])


func _step_dial(step: int, dial: Dictionary) -> void:
	# The settings file can hold any number: step from the nearest one here.
	var steps: Array = dial.steps
	var nearest := 0
	for i in steps.size():
		if absf(steps[i] - _dials[dial.id]) < absf(steps[nearest] - _dials[dial.id]):
			nearest = i
	_dials[dial.id] = steps[clampi(nearest + step, 0, steps.size() - 1)]
	_menu.save()
