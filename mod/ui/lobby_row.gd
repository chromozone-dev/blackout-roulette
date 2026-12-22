## Our line in the multiplayer lobby's menu, above CUSTOMIZE MATCH SETTINGS. It sits among the
## game's own rows, in their font, so the screen's flicker and scanlines go over it too, and it
## hides whenever they do. Click it, or press F1.
extends Label

const HOME := "ui/ui parent main/ui parent_lobby home"
const MODEL := HOME + "/customize match settings"
const MANAGER := "standalone managers/lobby ui"
const TEXT := "MUTATIONS AND RULES [F1]"
const ABOVE := 55.0 # halfway from START GAME to the host's messages (lobby ID copied)
const HOVER := 0.5  # how far the game's rows fade under the pointer

var _ui # the game's MP_LobbyUI: its cursor and button sounds
var _button: Button


## Joins the lobby's menu. False if the lobby has changed shape (a game update).
func join(lobby: Node, on_press: Callable) -> bool:
	var model = lobby.get_node_or_null(MODEL)
	var ui = lobby.get_node_or_null(MANAGER)
	if not model is Label or ui == null:
		return false
	for part in ["cursor", "speaker_button_press", "speaker_button_hover"]:
		if ui.get(part) == null:
			return false
	_ui = ui
	name = "blackout row"
	text = TEXT
	add_theme_font_override("font", model.get_theme_font("font"))
	add_theme_font_size_override("font_size", model.get_theme_font_size("font_size"))
	for c in ["font_color", "font_outline_color"]:
		add_theme_color_override(c, model.get_theme_color(c))
	add_theme_constant_override("outline_size", model.get_theme_constant("outline_size"))
	scale = model.scale
	model.get_parent().add_child(self)
	position = model.position - Vector2(0, ABOVE)
	_button = Button.new()
	_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_button.focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		_button.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	add_child(_button)
	_button.mouse_entered.connect(_hover.bind(true))
	_button.mouse_exited.connect(_hover.bind(false))
	_button.pressed.connect(func():
		_ui.speaker_button_press.play()
		_hover(false)
		on_press.call())
	return true


func _process(_delta: float) -> void:
	# As the game's own buttons do, while its intro runs or a controller is in use.
	_button.mouse_filter = Control.MOUSE_FILTER_STOP if _ui.cursor.cursor_visible else Control.MOUSE_FILTER_IGNORE


func _hover(on: bool) -> void:
	modulate.a = HOVER if on else 1.0
	_ui.cursor.SetCursorImage("hover" if on else "point")
	if on:
		_ui.speaker_button_hover.play()
