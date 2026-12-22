## Double Barrel: the two barrels at the bottom of the screen. Everyone sees which still hold a
## shell and which one was just used; on your turn you pick yours with the mouse wheel or Q / E
## (LB / RB on a controller). Never takes the mouse from the game: it only reads the wheel.
extends CanvasLayer

const Barrels = preload("../core/barrels.gd")
const Hud = preload("hud.gd")
const Wav = preload("fx/wav.gd")

const VERBS := {
	Barrels.MAGNIFIER: "CHECKED", Barrels.BEER: "RACKED", Barrels.INVERTER: "INVERTED",
}

var mod # blackout_roulette.gd
var _view: Control
var _font: Font
var _news := ""
var _shown := false
var _click := AudioStreamPlayer.new()


func _ready() -> void:
	layer = 89
	if ResourceLoader.exists(Hud.FONT_PATH):
		_font = load(Hud.FONT_PATH)
	else:
		_font = ThemeDB.fallback_font
	_click.stream = Wav.load_file((mod.get_script() as Script).resource_path.get_base_dir().path_join("assets/shotgun_pick.wav"))
	_click.volume_db = -8.0
	add_child(_click)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_view.offset_left = -196
	_view.offset_top = -118
	_view.offset_right = -14
	_view.offset_bottom = -12
	_view.visible = false
	_view.draw.connect(_draw_barrels)
	add_child(_view)


func on_load() -> void:
	_news = ""
	_shown = mod.double_barrel()
	_view.queue_redraw()


func on_round_over() -> void:
	_shown = false


## Which barrel an item was used on is public: half the fun is lying about what you saw.
func on_item(user: int, item: int, barrel: int) -> void:
	_news = "%s %s %s" % [mod.table.name_of(user).to_upper(), VERBS.get(item, "USED"), Barrels.NAMES[barrel]]


func on_shot(user: int, barrel: int) -> void:
	_news = "%s FIRED %s" % [mod.table.name_of(user).to_upper(), Barrels.NAMES[barrel]]


## You, when there's a choice to make: your turn, and nothing else in your hands.
func _chooser():
	if not _shown or not mod.table.in_match():
		return null
	var p = mod.table.props(mod.table.local_socket())
	if p == null or not p.has_turn or p.is_interacting_with_item or p.is_grabbing_items:
		return null
	return p if mod.table.current_turn_socket() == int(p.socket_number) else null


func _process(_delta: float) -> void:
	if not _shown and not _view.visible:
		return
	var showing: bool = _shown and mod.double_barrel() and mod.table.in_match()
	_view.visible = showing
	if not showing:
		return
	var p = _chooser()
	if p != null and (mod.args.has("play") or not mod.args.has("autoplay")):
		mod.barrels.select(0, int(p.socket_number), p.is_holding_shotgun)
	_view.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var step := 0
	if event is InputEventMouseButton and event.pressed:
		step = {MOUSE_BUTTON_WHEEL_UP: -1, MOUSE_BUTTON_WHEEL_DOWN: 1}.get(event.button_index, 0)
	elif event is InputEventKey and event.pressed and not event.echo:
		step = {KEY_Q: -1, KEY_E: 1}.get(event.physical_keycode, 0)
	elif event is InputEventJoypadButton and event.pressed:
		step = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get(event.button_index, 0)
	if step == 0:
		return
	var p = _chooser()
	if p == null:
		return
	var before: int = mod.barrels.selected
	mod.barrels.select(step, int(p.socket_number), p.is_holding_shotgun)
	if mod.barrels.selected != before and _click.stream != null:
		_click.play()
	_view.queue_redraw()


func _draw_barrels() -> void:
	var b = mod.barrels
	var p = _chooser()
	var picking: bool = p != null
	var w := _view.size.x
	var at := [Vector2(w / 2 - 22, 48), Vector2(w / 2 + 22, 48)]
	var lines := int(picking) + int(_news != "")
	_view.draw_rect(Rect2(0, 4 if picking else 22, w, (70 if picking else 52) + 14 * lines), Color(Hud.BG, 0.7))
	var picked: Array = []
	if picking:
		picked = [0, 1] if b.selected == Barrels.BOTH else [b.selected]
	var top := ""
	if picking:
		top = "BOTH BARRELS" if b.selected == Barrels.BOTH else "%s BARREL" % Barrels.NAMES[b.selected]
	_text(top, 21, Hud.YOU, 14)
	for i in 2:
		var on: bool = i in picked
		_view.draw_circle(at[i], 21, Hud.BG)
		_view.draw_arc(at[i], 19, 0, TAU, 32, Hud.YOU if on else Hud.DIM.darkened(0.35), 4.0 if on else 3.0)
		if b.loaded[i]:
			_view.draw_circle(at[i], 13, Color(0.72, 0.55, 0.25)) # the brass of a shell
			_view.draw_circle(at[i], 4.5, Color(0.42, 0.3, 0.12))
			_view.draw_arc(at[i], 4.5, 0, TAU, 16, Color(0.2, 0.14, 0.05), 1.5)
		else:
			_view.draw_circle(at[i], 13, Color(0.0, 0.0, 0.0))
	var y := 83.0
	if picking:
		var one_left: bool = b.choices(int(p.socket_number), p.is_holding_shotgun).size() < 2
		_text("THE LAST SHELL" if one_left else "WHEEL OR Q / E", y, Hud.DIM, 11)
		y += 14.0
	_text(_news, y, Hud.TEXT, 11)


func _text(text: String, y: float, color: Color, size: int) -> void:
	if text != "":
		_view.draw_string(_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, _view.size.x, size, color)
