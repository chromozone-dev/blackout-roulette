## A screen that looks like one of the game's own lobby terminal (compare CUSTOMIZE MATCH SETTINGS): its
## font, its green, its boxes. Extend it, add widgets to `page`, and call open_over().
##
## Over the lobby it replaces the game's menu while it's open; in a match it's on top of the table.
extends CanvasLayer

const Hud = preload("../sdk/hud.gd")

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

var editable := false # or its boxes don't do anything
var page: Control     # 960x540 in the middle, however wide the window is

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
var _help: Label


func _ready() -> void:
	layer = MATCH_LAYER
	if ResourceLoader.exists(Hud.FONT_PATH):
		_font = load(Hud.FONT_PATH)
	if ResourceLoader.exists(CHECK_PATH):
		_check = load(CHECK_PATH)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # nothing reaches the game behind it
	add_child(_root)
	_back = ColorRect.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_back)
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.offset_left = -480
	page.offset_top = -270
	page.offset_right = 480
	page.offset_bottom = 270
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(page)
	_root.visible = false


func is_open() -> bool:
	return _root.visible


## `lobby`: the multiplayer lobby's scene, which this screen replaces while it's open. Null: over
## whatever's there.
func open_over(lobby: Node = null) -> void:
	_take_over(lobby)
	layer = LOBBY_LAYER if _menu != null else MATCH_LAYER
	_back.color = Color(0, 0, 0, 1.0 if editable else 0.93)
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = true


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	Input.mouse_mode = _mouse_before
	point(false)
	if is_instance_valid(_menu):
		_menu.visible = true
	_ui = null
	_menu = null
	_popup = null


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
		on_wheel(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()


func on_wheel(_step: int) -> void:
	pass


# --- Widgets -------------------------------------------------------------------------------------------------

## Where say() puts its words: what the thing under the pointer does.
func help_line(where: Rect2) -> void:
	_help = text("", SIZE_SMALL)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_help.add_theme_constant_override("line_spacing", 2)
	_help.position = where.position
	_help.size = where.size
	page.add_child(_help)


func say(help: String) -> void:
	_help.text = help.to_upper()


func column(parent: Control, rect := Rect2()) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = rect.position
	box.size = rect.size
	parent.add_child(box)
	return box


func gap() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 12
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func section(words: String) -> Label:
	var l := text(words, SIZE_HEAD)
	l.custom_minimum_size.y = ROW_HEIGHT + 3
	return l


func row(help: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = ROW_HEIGHT
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_STOP if help != "" else Control.MOUSE_FILTER_IGNORE
	if help != "":
		line.mouse_entered.connect(say.bind(help))
	return line


## A box with a check mark if it's on, and what it's for. Clicking the words works too.
func check_row(label: String, on: bool, help: String, on_press: Callable) -> HBoxContainer:
	var line := row(help)
	var box := button("" if _check != null or not on else "X", on_press)
	if on and _check != null:
		box.icon = _check
		box.expand_icon = true
	line.add_child(box)
	var title := faded(text(label, SIZE_ROW), on)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.gui_input.connect(func(event):
		if editable and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and title.get_rect().has_point(event.position):
			press(on_press))
	return line


## Two boxes that step through a setting (`signs`: what's on them), and where it stands.
func pick_row(label: String, signs: String, help: String, step: Callable) -> HBoxContainer:
	var line := row(help)
	if editable:
		line.add_child(button(signs[0], func(): step.call(-1)))
		line.add_child(button(signs[1], func(): step.call(1)))
	line.add_child(text(label, SIZE_ROW))
	return line


func faded(c: Control, on: bool) -> Control:
	c.modulate.a = 1.0 if on else FADED
	return c


func button(words: String, on_press: Callable) -> Button:
	var b := action(words, on_press)
	b.custom_minimum_size = Vector2(BOX, BOX)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not editable and not words in ["<", ">"] # the view still has pages to turn
	b.mouse_filter = Control.MOUSE_FILTER_PASS # the row shows its help too
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = GREEN
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.set_content_margin_all(0)
	sb.content_margin_left = [0, 5, 3][mini(words.length(), 2)] # squeezed letters lean left in their room
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	return b


## Words to click, without a box.
func action(words: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = words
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
			point(true))
	b.mouse_exited.connect(func():
		b.self_modulate.a = 1.0
		point(false))
	b.pressed.connect(press.bind(on_press))
	return b


func text(words: String, size: int) -> Label:
	var l := Label.new()
	l.text = words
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


func press(on_press: Callable) -> void:
	if is_instance_valid(_ui):
		_ui.speaker_button_press.play()
	_pressed_at = Time.get_ticks_msec()
	on_press.call()


## The lobby's own pointer, and its tick, over something to click.
func point(at_button: bool) -> void:
	if not is_instance_valid(_ui):
		return
	_ui.cursor.SetCursorImage("hover" if at_button else "point")
	if at_button and Time.get_ticks_msec() - _pressed_at > 200: # a press redraws the button under the pointer
		_ui.speaker_button_hover.play()
