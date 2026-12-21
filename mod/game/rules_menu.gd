## F1: the Last Call rules.
##
## Outside a match it edits your own rules: what applies when you host. Every change is saved
## to the settings file straight away (game/settings.gd) and takes effect from the next match
## you host. In a match it shows the rules in play, read-only: the host's, sent with their hello.
extends CanvasLayer

const Rules = preload("../core/rules.gd")
const Drinks = preload("../core/drinks.gd")
const Lobby = preload("../core/lobby.gd")
const Items = preload("../core/items.gd")
const Hud = preload("hud.gd")

const MAX_COUNT := 10
const THRESHOLDS := [0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8]
const WHO := {
	"subject": "YOU DRINK", "others": "EVERYONE ELSE DRINKS",
	"handout": "YOU HAND OUT", "none": "",
}
const ITEMS_TEXT := {
	Lobby.AUTO: "AUTO", Lobby.ON: "ALWAYS", Lobby.OFF: "OFF",
}
const ITEMS_HELP := {
	Lobby.AUTO: "New items are in the briefcase only when every player has the same Blackout Roulette version.",
	Lobby.ON: "New items are always in the briefcase. A player without the mod will break when someone uses one.",
	Lobby.OFF: "No new items, ever.",
}
const IDLE_HELP := "Point at a rule to see what it does."

var settings # game/settings.gd while editing
var _config := {}
var _threshold := 0.5
var _items_in_play: Array = [] # the view: new items the host put in the briefcase
var _editable := false
var _mouse_before := Input.MOUSE_MODE_VISIBLE

var _font: Font
var _root: Control
var _title: Label
var _sub: Label
var _top: HBoxContainer
var _list: VBoxContainer
var _help: Label
var _reset: Button


func _ready() -> void:
	layer = 95
	if ResourceLoader.exists(Hud.FONT_PATH):
		_font = load(Hud.FONT_PATH)
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


## Your own rules, editable.
func open_editor(s) -> void:
	settings = s
	_editable = true
	_config = s.rules()
	_threshold = s.brave_blank_threshold
	_title.text = "LAST CALL RULES"
	_open()


## The rules of the match in progress, read-only. `items`: the new items in play (keys).
func open_view(config: Dictionary, threshold: float, label: String, items: Array = []) -> void:
	settings = null
	_items_in_play = items.duplicate()
	_editable = false
	_config = config.duplicate(true)
	_threshold = threshold
	_title.text = "THIS MATCH: %s" % label.to_upper()
	_open()


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	Input.mouse_mode = _mouse_before


func _open() -> void:
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_help.text = IDLE_HELP
	_refresh()
	_root.visible = true


func _input(event: InputEvent) -> void:
	if _root.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


# --- Contents ---------------------------------------------------------------------------------

func _refresh() -> void:
	_sub.text = ("YOUR RULES WHEN YOU HOST · SAVED AS YOU GO · APPLY FROM YOUR NEXT MATCH" if _editable
		else "THE HOST'S RULES · CHANGE YOURS BETWEEN MATCHES")
	_reset.visible = _editable and not settings.overrides.is_empty()
	for c in _top.get_children():
		c.queue_free()
	for c in _list.get_children():
		c.queue_free()
	if _editable:
		var preset_text: String = settings.preset.to_upper() + (" (TWEAKED)" if not settings.overrides.is_empty() else "")
		_top.add_child(_setting("PRESET", preset_text, _next_preset,
			"Casual: sips only. Standard: your house rules. Degenerate: everything on, harder. Sober: water. Picking one resets the rules below."))
		_top.add_child(_setting("NEW ITEMS", ITEMS_TEXT.get(settings.items, "AUTO"), _next_items, ITEMS_HELP.get(settings.items, "")))
	_top.add_child(_setting("BRAVE BLANK ABOVE", "%d%%" % roundi(_threshold * 100), _next_threshold,
		"Brave Blank needs the odds of a live above this. Cold Feet is the mirror: a blank above it."))
	_list.add_child(_section("IN THE BRIEFCASE" if _editable else "IN THE BRIEFCASE THIS MATCH"))
	for key in Items.ORDER:
		_list.add_child(_item_row(key))
	_list.add_child(_section("DRINKS"))
	for id in Rules.ORDER:
		if _config.has(id):
			_list.add_child(_rule_row(id))
	if not _editable:
		for b in _top.find_children("*", "Button", true, false) + _list.find_children("*", "Button", true, false):
			b.disabled = true


func _rule_row(id: String) -> Control:
	var c: Dictionary = _config[id]
	var on := bool(c.enabled)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_entered.connect(func(): _help.text = _describe(id))
	row.mouse_filter = Control.MOUSE_FILTER_PASS

	var toggle := _button("ON" if on else "OFF", func(): _change(id, "enabled", not on))
	toggle.custom_minimum_size.x = 44
	toggle.add_theme_color_override("font_color", Hud.YOU if on else Hud.DIM)
	toggle.add_theme_color_override("font_disabled_color", Hud.YOU if on else Hud.DIM)
	row.add_child(toggle)

	var title := _text(String(Rules.INFO[id].title), Hud.TEXT if on else Hud.DIM, Hud.SIZE_DETAIL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(title)

	if id == "closing_time":
		row.add_child(_count_box(id, "SIPS x%d" % int(c.count), 2, 5))
		return row
	var kind := _button(String(c.kind).to_upper(), func(): _change(id, "kind", _next_of(Drinks.KINDS, c.kind)))
	kind.custom_minimum_size.x = 64
	row.add_child(kind)
	if c.kind in Drinks.COUNTED:
		row.add_child(_count_box(id, str(int(c.count)), 1, MAX_COUNT))
	else:
		var spacer := Control.new()
		spacer.custom_minimum_size.x = 92
		row.add_child(spacer)
	for b in row.get_children():
		if b is Control and b != title:
			b.mouse_entered.connect(func(): _help.text = _describe(id))
	return row


func _section(text: String) -> Control:
	var l := _text(text, Hud.EDGE.lightened(0.35), Hud.SIZE_NOTE)
	l.custom_minimum_size.y = 22
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


## A new item: in the briefcase or not. Editing, the host's own switch; viewing, whether it's in
## this match.
func _item_row(key: String) -> Control:
	var on: bool = settings.item_enabled(key) if _editable else key in _items_in_play
	var help := "%s. %s" % [Items.ITEM_HELP[key], "In the briefcase." if on else "Left out."]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(func(): _help.text = help)
	var toggle := _button("ON" if on else "OFF", func(): _toggle_item(key))
	toggle.custom_minimum_size.x = 44
	toggle.add_theme_color_override("font_color", Hud.YOU if on else Hud.DIM)
	toggle.add_theme_color_override("font_disabled_color", Hud.YOU if on else Hud.DIM)
	toggle.mouse_entered.connect(func(): _help.text = help)
	row.add_child(toggle)
	var title := _text(Items.name_of(key), Hud.TEXT if on else Hud.DIM, Hud.SIZE_DETAIL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	return row


func _toggle_item(key: String) -> void:
	if not _editable:
		return
	settings.toggle_item(key)
	_save()


func _count_box(id: String, text: String, lo: int, hi: int) -> Control:
	var n := int(_config[id].count)
	var box := HBoxContainer.new()
	box.custom_minimum_size.x = 92
	var l := _text(text, Hud.TEXT, Hud.SIZE_DETAIL)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _editable:
		box.add_child(_button("-", func(): _change(id, "count", maxi(lo, n - 1))))
	box.add_child(l)
	if _editable:
		box.add_child(_button("+", func(): _change(id, "count", mini(hi, n + 1))))
	return box


func _describe(id: String) -> String:
	var c: Dictionary = _config[id]
	var info: Dictionary = Rules.INFO[id]
	var text := String(info.desc)
	var who := String(WHO.get(info.who, ""))
	if who != "" and c.enabled:
		text += "  %s %s." % [who, Drinks.label(c.kind, int(c.count))]
	return text


func _setting(label: String, value: String, on_press: Callable, help: String) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_text(label, Hud.DIM, Hud.SIZE_NOTE))
	var b := _button(value, on_press)
	b.mouse_entered.connect(func(): _help.text = help)
	box.add_child(b)
	return box


# --- Changes (editor only) ----------------------------------------------------------------------

func _change(id: String, key: String, value) -> void:
	if not _editable:
		return
	_config[id][key] = value
	settings.overrides = Rules.overrides_between(settings.preset, _config)
	_save()
	_help.text = _describe(id)


func _next_preset() -> void:
	settings.preset = _next_of(Rules.PRESETS, settings.preset)
	settings.overrides = {}
	_config = settings.rules()
	_save()


func _next_items() -> void:
	settings.items = _next_of(Lobby.MODES, settings.items)
	_save()
	_help.text = ITEMS_HELP.get(settings.items, "")


func _next_threshold() -> void:
	if not _editable:
		return
	var i := THRESHOLDS.find(_threshold)
	_threshold = THRESHOLDS[(i + 1) % THRESHOLDS.size()]
	settings.brave_blank_threshold = _threshold
	_save()


func _reset_rules() -> void:
	settings.overrides = {}
	_config = settings.rules()
	_save()


func _save() -> void:
	settings.save()
	_refresh()


static func _next_of(options: Array, current):
	var i := options.find(current)
	return options[(i + 1) % options.size()]


# --- Widgets ----------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # nothing reaches the game behind it
	_root.theme = _theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Hud.BG, 0.97)
	sb.border_color = Hud.EDGE
	sb.set_border_width_all(2)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.17
	panel.anchor_right = 0.83
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.94
	_root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var head := HBoxContainer.new()
	_title = _text("LAST CALL RULES", Hud.EDGE.lightened(0.35), Hud.SIZE_TITLE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(_button("CLOSE (F1)", close))
	box.add_child(head)
	_sub = _text("", Hud.DIM, Hud.SIZE_NOTE)
	box.add_child(_sub)

	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 12)
	box.add_child(_top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inset := MarginContainer.new() # keep the scrollbar off the + buttons
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", 14)
	scroll.add_child(inset)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	inset.add_child(_list)

	var foot := HBoxContainer.new()
	_help = _text(IDLE_HELP, Hud.DIM, Hud.SIZE_NOTE)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.custom_minimum_size.y = 34
	_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_help)
	_reset = _button("RESET TO PRESET", _reset_rules)
	_reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_reset)
	box.add_child(foot)


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func _text(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _theme() -> Theme:
	var t := Theme.new()
	if _font != null:
		t.default_font = _font
	t.default_font_size = Hud.SIZE_DETAIL
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {
			"normal": Color(0.12, 0.1, 0.09), "hover": Color(0.3, 0.06, 0.04),
			"pressed": Hud.EDGE, "disabled": Color(0.08, 0.07, 0.07),
		}[state]
		sb.set_content_margin_all(3)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		t.set_stylebox(state, "Button", sb)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Hud.TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Hud.TEXT)
	t.set_color("font_color", "Label", Hud.TEXT)
	return t
