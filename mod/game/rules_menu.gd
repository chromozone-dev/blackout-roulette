## F1: the mutations (core/mutations.gd) and the Last Call rules, as one more screen of the game's
## lobby terminal: its font, its green, its boxes (compare CUSTOMIZE MATCH SETTINGS).
##
## Outside a match it edits your own rules: what applies when you host. Every change is saved
## to the settings file straight away (game/settings.gd) and takes effect from the next match
## you host. In a match it shows the rules in play, read-only: the host's, sent with their hello.
extends CanvasLayer

const Rules = preload("../core/rules.gd")
const Drinks = preload("../core/drinks.gd")
const Lobby = preload("../core/lobby.gd")
const Items = preload("../core/items.gd")
const Mutations = preload("../core/mutations.gd")
const Hud = preload("hud.gd")

const MAX_COUNT := 10
const THRESHOLDS := [0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8]
const WHO := {
	"subject": "You drink", "others": "Everyone else drinks",
	"handout": "You hand out", "none": "",
}
const ITEMS_TEXT := {
	Lobby.AUTO: "IF ALL HAVE THE MOD", Lobby.ON: "ALWAYS", Lobby.OFF: "NEVER",
}
const ITEMS_HELP := {
	Lobby.AUTO: "New items are in the briefcase only when every player has the same Blackout Roulette version.",
	Lobby.ON: "New items are always in the briefcase. A player without the mod will break when someone uses one.",
	Lobby.OFF: "No new items, ever.",
}
const PRESET_HELP := "Casual: sips only. Standard: your house rules. Degenerate: everything on, harder. Sober: water. Picking one resets the drink calls."
const THRESHOLD_HELP := "Brave Blank needs the odds of a live above this. Cold Feet is the mirror: a blank above it."
const IDLE_HELP := "Point at anything to see what it does."

## Over the lobby's menu, but under its scanlines and colour bleed, so they cover this screen too.
## Those are on layer 1 as well: within a layer, the lower index in its parent goes first, and
## _take_over makes sure that's ours. In a match, over everything.
const LOBBY_LAYER := 1
const LOBBY_EFFECTS := "ui/vhs bleed"
const MATCH_LAYER := 95
const LOBBY_MANAGER := "standalone managers/lobby ui"
const LOBBY_MENU := "ui/ui parent main"
const LOBBY_POPUP := "ui/ui parent_popup window"

## The look, measured off the game's screen. It renders at 960x540 and scales up.
const GREEN := Color(0, 1, 0)
const SQUEEZE := 0.64 # how narrow the lobby sets its font
const ADVANCE := 0.667 # the font's letter width (it's monospaced), in ems
const LEADING := 0.24 # room to take off above and below a line, or it won't fit a box
const SIZE_TITLE := 25
const SIZE_HEAD := 21
const SIZE_ROW := 18
const SIZE_SMALL := 14
const BOX := 19.0
const ROW_HEIGHT := 24.0
const FADED := 0.5 # under the pointer, as the game's buttons do, and anything switched off
const CHECK_PATH := "res://multiplayer/misc/mp_icon checkmark.png"
const LEFT := Rect2(130, 34, 350, 380)
const HELP := Rect2(130, 424, 350, 66)
const RIGHT := Rect2(500, 34, 350, 380)
const ACTIONS_Y := 494.0
const PAGE_ROWS := 14

var settings # game/settings.gd while editing
var version := "" # shown on top, so friends can compare
var _config := {}
var _threshold := 0.5
var _items_in_play: Array = [] # the view: new items the host put in the briefcase
var _mutations_in_play: Array = [] # the view: what this match runs
var _editable := false
var _page := 0 # of the drink calls
var _pages := 1
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _pressed_at := -1000

var _ui = null      # the game's MP_LobbyUI while open over the lobby: its pointer and button sounds
var _menu: Control  # the lobby's own menu, hidden meanwhile: it gets clicks first otherwise
var _popup: Control # the lobby's message window: it needs seeing, so this screen makes way

var _font: Font
var _fonts := {} # size -> the font, squeezed
var _check: Texture2D
var _root: Control
var _back: ColorRect
var _title: Label
var _sub: Label
var _mutes: VBoxContainer  # the mutations
var _rules: VBoxContainer  # Last Call's settings and new items
var _calls: VBoxContainer  # right: the drink calls, a page at a time
var _help: Label
var _reset: Button
var _return: Button


func _ready() -> void:
	layer = MATCH_LAYER
	if ResourceLoader.exists(Hud.FONT_PATH):
		_font = load(Hud.FONT_PATH)
	if ResourceLoader.exists(CHECK_PATH):
		_check = load(CHECK_PATH)
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


## Your own rules, editable. `lobby`: the multiplayer lobby's scene, which this screen replaces
## while it's open.
func open_editor(s, lobby: Node = null) -> void:
	if is_open():
		return
	settings = s
	_editable = true
	_config = s.rules()
	_threshold = s.brave_blank_threshold
	_title.text = ("BLACKOUT ROULETTE V" + version) if version != "" else "BLACKOUT ROULETTE"
	_take_over(lobby)
	_open()


## The match in progress, read-only. `items`: the new items in play (keys).
func open_view(config: Dictionary, threshold: float, label: String, items: Array, mutations: Array) -> void:
	if is_open():
		return
	settings = null
	_mutations_in_play = mutations.duplicate()
	_items_in_play = items.duplicate()
	_editable = false
	_config = config.duplicate(true)
	_threshold = threshold
	_title.text = "THIS MATCH: %s" % label.to_upper() if _has(Mutations.LAST_CALL) else "THIS MATCH"
	_open()


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	Input.mouse_mode = _mouse_before
	_point(false)
	if is_instance_valid(_menu):
		_menu.visible = true
	_ui = null
	_menu = null
	_popup = null


func _open() -> void:
	layer = LOBBY_LAYER if _menu != null else MATCH_LAYER
	_back.color = Color(0, 0, 0, 1.0 if _editable else 0.93)
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_page = 0
	_say(IDLE_HELP)
	_refresh()
	_root.visible = true


## If the lobby has changed shape (a game update), this opens on top of everything instead.
func _take_over(lobby: Node) -> void:
	if lobby == null:
		return
	var menu = lobby.get_node_or_null(LOBBY_MENU)
	var popup = lobby.get_node_or_null(LOBBY_POPUP)
	var ui = lobby.get_node_or_null(LOBBY_MANAGER)
	if not menu is Control or not popup is Control or ui == null:
		return
	for part in ["cursor", "speaker_button_press", "speaker_button_hover"]:
		if ui.get(part) == null:
			return
	var effects = lobby.get_node_or_null(LOBBY_EFFECTS)
	if effects == null or effects.get_index() <= get_index():
		return
	_ui = ui
	_menu = menu
	_popup = popup
	_menu.visible = false


func _process(_delta: float) -> void:
	if _root.visible and is_instance_valid(_popup) and _popup.visible:
		close()


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()


# --- Contents ---------------------------------------------------------------------------------

func _refresh() -> void:
	_point(false) # the button under the pointer is about to go
	var last_call := _has(Mutations.LAST_CALL)
	_sub.text = "(YOUR RULES WHEN YOU HOST, FROM THE NEXT MATCH)" if _editable else "(THE HOST'S RULES)"
	_reset.visible = _editable and last_call and not settings.overrides.is_empty()
	for box in [_mutes, _rules, _calls]:
		for c in box.get_children():
			c.queue_free()

	_mutes.add_child(_section("MUTATIONS"))
	for id in Mutations.ORDER:
		_mutes.add_child(_check_row(Mutations.title(id), _has(id), Mutations.CATALOG[id].about, func(): _toggle_mutation(id)))
	if _editable and _recommended() != "":
		_mutes.add_child(_recommended_row())

	_rules.visible = last_call
	_calls.visible = last_call
	if not last_call:
		_mutes.add_child(_gap())
		_mutes.add_child(_text("(LAST CALL IS OFF: NO DRINK CALLS, NO NEW ITEMS)", SIZE_SMALL))
		return

	_rules.add_child(_section("HOUSE RULES"))
	if _editable:
		var tweaked := " (TWEAKED)" if not settings.overrides.is_empty() else ""
		_rules.add_child(_pick_row("PRESET: " + settings.preset.to_upper() + tweaked, "<>", PRESET_HELP, _step_preset))
	_rules.add_child(_pick_row("BRAVE BLANK ABOVE: %d%%" % roundi(_threshold * 100), "-+", THRESHOLD_HELP, _step_threshold))
	_rules.add_child(_gap())
	_rules.add_child(_section("NEW ITEMS"))
	if _editable:
		_rules.add_child(_pick_row("IN GAME: " + ITEMS_TEXT.get(settings.items, ITEMS_TEXT[Lobby.AUTO]), "<>", ITEMS_HELP.get(settings.items, ""), _step_items))
	for key in Items.ORDER:
		_rules.add_child(_item_row(key))

	var ids := Rules.ORDER.filter(func(id): return _config.has(id) and (id != "both_barrels" or _has(Mutations.DOUBLE_BARREL)))
	_pages = maxi(1, ceili(ids.size() / float(PAGE_ROWS)))
	_page = clampi(_page, 0, _pages - 1)
	_calls.add_child(_pager())
	for i in ids.size():
		var row := _rule_row(ids[i])
		row.visible = i / PAGE_ROWS == _page
		_calls.add_child(row)


func _has(id: String) -> bool:
	return settings.has_mutation(id) if _editable else id in _mutations_in_play


## The match settings that suit the mutations that are on ("" if none asks for any).
func _recommended() -> String:
	return ", ".join(Mutations.ORDER.filter(func(id): return _has(id)).map(func(id): return Mutations.recommended_text(id)).filter(func(t): return t != ""))


## Fill in the match settings that suit the mutations, or leave them to the game.
func _recommended_row() -> Control:
	var on: bool = settings.recommended_settings
	var help := "Fills in what you left alone in the match customization: %s. Anything you set there yourself wins. Your own settings are back after the match." % _recommended()
	return _check_row("RECOMMENDED MATCH SETTINGS", on, help, func():
		settings.recommended_settings = not on
		_save())


## A new item: in the briefcase or not. Editing, the host's own switch; viewing, whether it's in
## this match.
func _item_row(key: String) -> Control:
	var on: bool = settings.item_enabled(key) if _editable else key in _items_in_play
	var help := "%s. %s" % [Items.ITEM_HELP[key], "In the briefcase." if on else "Left out."]
	return _check_row(Items.name_of(key), on, help, func(): _toggle_item(key))


## Which drink calls are showing.
func _pager() -> Control:
	var row := _row("")
	if _pages > 1:
		row.add_child(_button("<", func(): _turn_page(-1)))
		row.add_child(_button(">", func(): _turn_page(1)))
	row.add_child(_text("DRINK CALLS" + (": PAGE %d/%d" % [_page + 1, _pages] if _pages > 1 else ""), SIZE_HEAD))
	row.custom_minimum_size.y = ROW_HEIGHT + 6
	return row


func _rule_row(id: String) -> Control:
	var c: Dictionary = _config[id]
	var on := bool(c.enabled)
	var row := _check_row(String(Rules.INFO[id].title), on, _describe(id), func(): _change(id, "enabled", not on))
	var amount := "%d" % int(c.count)
	if id == "closing_time":
		amount = "x%d" % int(c.count)
	if not _editable:
		var label := Drinks.label(c.kind, int(c.count)) if id != "closing_time" else "SIPS " + amount
		row.add_child(_faded(_text(label.to_upper(), SIZE_ROW), on))
		return row
	var counted: bool = id == "closing_time" or c.kind in Drinks.COUNTED
	if id == "closing_time":
		row.add_child(_faded(_text("SIPS", SIZE_ROW), on))
	else:
		var kind := _button(String(c.kind).to_upper(), func(): _change(id, "kind", _step_of(Drinks.KINDS, c.kind, 1)))
		kind.custom_minimum_size.x = 58
		row.add_child(_faded(kind, on))
	var box := HBoxContainer.new() # as wide with or without a number, so the kinds line up
	box.custom_minimum_size.x = 72
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_faded(box, on))
	if counted:
		var lo := 2 if id == "closing_time" else 1
		var hi := 5 if id == "closing_time" else MAX_COUNT
		var n := int(c.count)
		var number := _text(amount, SIZE_ROW)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(_button("-", func(): _change(id, "count", maxi(lo, n - 1))))
		box.add_child(number)
		box.add_child(_button("+", func(): _change(id, "count", mini(hi, n + 1))))
	return row


func _describe(id: String) -> String:
	var c: Dictionary = _config[id]
	var info: Dictionary = Rules.INFO[id]
	var text := String(info.desc)
	if id == "brave_blank" and _has(Mutations.DOUBLE_BARREL):
		text = "Shoot yourself at even odds, without checking the barrel, and hit a blank."
	var who := String(WHO.get(info.who, ""))
	if who != "" and c.enabled:
		text += " %s: %s." % [who, Drinks.label(c.kind, int(c.count))]
	return text


# --- Changes (editor only) ----------------------------------------------------------------------

func _toggle_mutation(id: String) -> void:
	if not _editable:
		return
	settings.toggle_mutation(id)
	_save()


func _toggle_item(key: String) -> void:
	if not _editable:
		return
	settings.toggle_item(key)
	_save()


func _change(id: String, key: String, value) -> void:
	if not _editable:
		return
	_config[id][key] = value
	settings.overrides = Rules.overrides_between(settings.preset, _config)
	_save()
	_say(_describe(id))


func _step_preset(step: int) -> void:
	settings.preset = _step_of(Rules.PRESETS, settings.preset, step)
	settings.overrides = {}
	_config = settings.rules()
	_save()


func _step_items(step: int) -> void:
	settings.items = _step_of(Lobby.MODES, settings.items, step)
	_save()
	_say(ITEMS_HELP.get(settings.items, ""))


func _step_threshold(step: int) -> void:
	if not _editable:
		return
	# The settings file can hold any number: step from the nearest one here.
	var nearest := 0
	for i in THRESHOLDS.size():
		if absf(THRESHOLDS[i] - _threshold) < absf(THRESHOLDS[nearest] - _threshold):
			nearest = i
	_threshold = THRESHOLDS[clampi(nearest + step, 0, THRESHOLDS.size() - 1)]
	settings.brave_blank_threshold = _threshold
	_save()


func _reset_rules() -> void:
	settings.overrides = {}
	_config = settings.rules()
	_save()


func _turn_page(step: int) -> void:
	var to := clampi(_page + step, 0, _pages - 1)
	if to != _page:
		_page = to
		_refresh()


func _save() -> void:
	settings.save()
	_refresh()


static func _step_of(options: Array, current, step: int):
	return options[posmod(options.find(current) + step, options.size())]


# --- Widgets ----------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # nothing reaches the game behind it
	add_child(_root)
	_back = ColorRect.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_back)

	var page := Control.new() # 960x540 in the middle, however wide the window is
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.offset_left = -480
	page.offset_top = -270
	page.offset_right = 480
	page.offset_bottom = 270
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(page)

	var left := _column(page, LEFT)
	_title = _text("", SIZE_TITLE)
	_title.custom_minimum_size.y = 30
	left.add_child(_title)
	_sub = _text("", SIZE_SMALL)
	left.add_child(_sub)
	left.add_child(_gap())
	_mutes = _column(left)
	left.add_child(_gap())
	_rules = _column(left)
	_calls = _column(page, RIGHT)

	_help = _text("", SIZE_SMALL)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_help.add_theme_constant_override("line_spacing", 2)
	_help.position = HELP.position
	_help.size = HELP.size
	page.add_child(_help)

	_reset = _action("REVERT TO PRESET", _reset_rules)
	_reset.position = Vector2(RIGHT.position.x, ACTIONS_Y)
	page.add_child(_reset)
	_return = _action("RETURN [F1]", close)
	_return.position = Vector2(LEFT.position.x, ACTIONS_Y)
	page.add_child(_return)


func _column(parent: Control, rect := Rect2()) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = rect.position
	box.size = rect.size
	parent.add_child(box)
	return box


func _gap() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 12
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _section(text: String) -> Label:
	var l := _text(text, SIZE_HEAD)
	l.custom_minimum_size.y = ROW_HEIGHT + 3
	return l


func _row(help: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_STOP if help != "" else Control.MOUSE_FILTER_IGNORE
	if help != "":
		row.mouse_entered.connect(_say.bind(help))
	return row


## A box with a check mark if it's on, and what it's for. Clicking the words works too.
func _check_row(label: String, on: bool, help: String, on_press: Callable) -> HBoxContainer:
	var row := _row(help)
	var box := _button("" if _check != null or not on else "X", on_press)
	if on and _check != null:
		box.icon = _check
		box.expand_icon = true
	row.add_child(box)
	var title := _faded(_text(label, SIZE_ROW), on)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.gui_input.connect(func(event):
		if _editable and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and title.get_rect().has_point(event.position):
			_press(on_press))
	return row


## Two boxes that step through a setting (`signs`: what's on them), and where it stands.
func _pick_row(label: String, signs: String, help: String, step: Callable) -> HBoxContainer:
	var row := _row(help)
	if _editable:
		row.add_child(_button(signs[0], func(): step.call(-1)))
		row.add_child(_button(signs[1], func(): step.call(1)))
	row.add_child(_text(label, SIZE_ROW))
	return row


func _faded(c: Control, on: bool) -> Control:
	c.modulate.a = 1.0 if on else FADED
	return c


func _button(text: String, on_press: Callable) -> Button:
	var b := _action(text, on_press)
	b.custom_minimum_size = Vector2(BOX, BOX)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not _editable and not text in ["<", ">"] # the view still has pages to turn
	b.mouse_filter = Control.MOUSE_FILTER_PASS # the row shows its help too
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = GREEN
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.set_content_margin_all(0)
	sb.content_margin_left = [0, 5, 3][mini(text.length(), 2)] # squeezed letters lean left in their room
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	return b


## Words to click, without a box.
func _action(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	_style(b, SIZE_ROW)
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_disabled_color"]:
		b.add_theme_color_override(state, GREEN if not state.begins_with("icon") else Color.WHITE)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.self_modulate.a = FADED
			_point(true))
	b.mouse_exited.connect(func():
		b.self_modulate.a = 1.0
		_point(false))
	b.pressed.connect(_press.bind(on_press))
	return b


func _text(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	_style(l, size)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style(c: Control, size: int) -> void:
	if _font != null:
		if not _fonts.has(size):
			var f := FontVariation.new()
			f.base_font = _font
			f.variation_transform = Transform2D(Vector2(SQUEEZE, 0), Vector2(0, 1), Vector2.ZERO)
			# That narrows the letters, not the room each one takes.
			f.spacing_glyph = -roundi((1.0 - SQUEEZE) * ADVANCE * size)
			f.spacing_top = -roundi(LEADING * size)
			f.spacing_bottom = -roundi(LEADING * size)
			_fonts[size] = f
		c.add_theme_font_override("font", _fonts[size])
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", GREEN)
	c.add_theme_color_override("font_outline_color", GREEN)
	c.add_theme_constant_override("outline_size", 1) # as heavy as the game's


func _say(help: String) -> void:
	_help.text = help.to_upper()


func _press(on_press: Callable) -> void:
	if is_instance_valid(_ui):
		_ui.speaker_button_press.play()
	_pressed_at = Time.get_ticks_msec()
	on_press.call()


## The lobby's own pointer, and its tick, over something to click.
func _point(at_button: bool) -> void:
	if not is_instance_valid(_ui):
		return
	_ui.cursor.SetCursorImage("hover" if at_button else "point")
	if at_button and Time.get_ticks_msec() - _pressed_at > 200: # a press redraws the button under the pointer
		_ui.speaker_button_hover.play()
