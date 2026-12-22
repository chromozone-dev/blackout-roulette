## On-screen callouts and the bar tab. Never takes mouse input; never blocks the game.
extends CanvasLayer

const Drinks = preload("../core/drinks.gd")

const FONT_PATH := "res://fonts/fake receipt.otf"
const SOUND_PATH := "res://multiplayer/audio/misc audio/mp_info change beep.ogg"
const BG := Color(0.03, 0.03, 0.03, 0.88)
const EDGE := Color(0.55, 0.06, 0.04)
const TEXT := Color(0.93, 0.90, 0.84)
const DIM := Color(0.62, 0.60, 0.56)
const YOU := Color(1.0, 0.72, 0.18)
## The game renders at 960x540 and scales up, so sizes are for 540p.
const SIZE_TITLE := 30
const SIZE_DETAIL := 14
const SIZE_LINE := 17
const SIZE_NOTE := 13

var _font: Font
var _queue: Array = []
var _busy := false
var _card: PanelContainer
var _card_box: VBoxContainer
var _tab_panel: PanelContainer
var _tab_box: VBoxContainer
var _note: Label
var _note_fade: Tween
var _hint: Label
var _beep: AudioStreamPlayer
var _tab_pinned_until := 0.0

## Testing (--blackout-screenshots=N): save the first N callouts to user://screenshots/.
var screenshots_left := 0
var screenshot_tab := false

## Filled in by the mod before showing anything.
var names := {}            # socket -> name
var local_socket := -1
var tab_source # core/tab.gd (RefCounted)
var tab_on := true # off when there are no drinks to count (Last Call is off)


func _ready() -> void:
	layer = 90
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	_beep = AudioStreamPlayer.new()
	if ResourceLoader.exists(SOUND_PATH):
		_beep.stream = load(SOUND_PATH)
	_beep.volume_db = -4.0
	add_child(_beep)
	_build_card()
	_build_tab()
	_build_note()
	_hint = _label("", SIZE_NOTE, DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 14
	_hint.offset_top = -30
	_hint.offset_bottom = -10
	_hint.offset_right = 600
	add_child(_hint)


func clear() -> void:
	_queue.clear()
	_card.visible = false
	_tab_panel.visible = false
	_note.visible = false
	_tab_pinned_until = 0.0


func show_call(call: Dictionary) -> void:
	_queue.append(call)
	if not _busy:
		_drain()


func show_note(text: String, seconds: float = 6.0) -> void:
	_note.text = text
	_note.visible = true
	_note.modulate.a = 1.0
	if _note_fade != null:
		_note_fade.kill() # an older note's fade would take this one down early
	var t := create_tween()
	_note_fade = t
	t.tween_interval(seconds)
	t.tween_property(_note, "modulate:a", 0.0, 0.8)
	t.tween_callback(func(): _note.visible = false)


## A standing line in the bottom-left corner ("" hides it).
func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


## Show the tab for a while (end of match), on top of the hold-Tab behaviour.
func pin_tab(seconds: float) -> void:
	if not tab_on:
		return
	_tab_pinned_until = Time.get_ticks_msec() / 1000.0 + seconds
	_refresh_tab()
	if screenshot_tab:
		await get_tree().create_timer(0.5).timeout
		_screenshot("tab")


func _screenshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var path := "user://screenshots/%d_%s.png" % [Time.get_ticks_msec(), name]
	get_viewport().get_texture().get_image().save_png(path)


func _process(_delta: float) -> void:
	if not tab_on:
		_tab_panel.visible = false
		return
	var pinned := Time.get_ticks_msec() / 1000.0 < _tab_pinned_until
	var want := pinned or (Input.is_physical_key_pressed(KEY_TAB) and not names.is_empty())
	if want and not _tab_panel.visible:
		_refresh_tab()
	_tab_panel.visible = want


func _drain() -> void:
	_busy = true
	while not _queue.is_empty():
		var call: Dictionary = _queue.pop_front()
		_fill_card(call)
		_card.visible = true
		_card.modulate.a = 0.0
		_beep.play()
		var t := create_tween()
		t.tween_property(_card, "modulate:a", 1.0, 0.15)
		await t.finished
		if screenshots_left > 0:
			screenshots_left -= 1
			_screenshot("call_%s" % call.get("rule", "x"))
		await get_tree().create_timer(3.4 + 0.5 * call.get("drinks", []).size(), true).timeout
		t = create_tween()
		t.tween_property(_card, "modulate:a", 0.0, 0.3)
		await t.finished
		_card.visible = false
	_busy = false


func _fill_card(call: Dictionary) -> void:
	for c in _card_box.get_children():
		c.queue_free()
	_card_box.add_child(_label(String(call.title), SIZE_TITLE, EDGE.lightened(0.35)))
	var subject := int(call.get("subject", -1))
	var detail := String(call.get("detail", "")).replace("{subject}", _name(subject))
	if detail != "":
		_card_box.add_child(_label(detail, SIZE_DETAIL, DIM))
	var drinks: Array = call.get("drinks", [])
	for d in drinks:
		var you := int(d.socket) == local_socket
		var who := "YOU" if you else _name(int(d.socket))
		_card_box.add_child(_label("%s  —  %s" % [who, Drinks.label(d.kind, int(d.count))], SIZE_LINE, YOU if you else TEXT))
	var handout: Dictionary = call.get("handout", {})
	if not handout.is_empty():
		var you := subject == local_socket
		var who := "YOU HAND" if you else _name(subject) + " HANDS"
		_card_box.add_child(_label("%s OUT %s" % [who, Drinks.label(handout.kind, int(handout.count))], SIZE_LINE, YOU if you else TEXT))


func _refresh_tab() -> void:
	for c in _tab_box.get_children():
		c.queue_free()
	_tab_box.add_child(_label("THE TAB", SIZE_TITLE, EDGE.lightened(0.35)))
	if tab_source == null:
		return
	var sockets: Array = names.keys()
	for s in tab_source.ranking(sockets):
		var you := int(s) == local_socket
		var owed: String = tab_source.summary(int(s))
		var line := "%s  —  %s" % ["YOU" if you else _name(int(s)), owed if owed != "" else "CLEAN"]
		_tab_box.add_child(_label(line, SIZE_LINE, YOU if you else TEXT))


func _name(socket: int) -> String:
	return String(names.get(socket, "SEAT %d" % socket)).to_upper()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	return sb


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _panel_style())
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.anchor_left = 0.26
	_card.anchor_right = 0.74
	_card.offset_left = 0
	_card.offset_right = 0
	_card.offset_top = 12
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card_box = VBoxContainer.new()
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_box)
	_card.visible = false
	add_child(_card)


func _build_tab() -> void:
	_tab_panel = PanelContainer.new()
	_tab_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_panel.add_theme_stylebox_override("panel", _panel_style())
	_tab_panel.set_anchors_preset(Control.PRESET_CENTER)
	_tab_panel.anchor_left = 0.28
	_tab_panel.anchor_right = 0.72
	_tab_panel.anchor_top = 0.24
	_tab_panel.anchor_bottom = 0.24
	_tab_panel.offset_left = 0
	_tab_panel.offset_right = 0
	_tab_panel.offset_top = 0
	_tab_panel.offset_bottom = 0
	_tab_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tab_box = VBoxContainer.new()
	_tab_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_panel.add_child(_tab_box)
	_tab_panel.visible = false
	add_child(_tab_panel)


func _build_note() -> void:
	_note = Label.new()
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_note.offset_top = -40
	_note.offset_bottom = -12
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", SIZE_NOTE)
	_note.add_theme_color_override("font_color", DIM)
	if _font != null:
		_note.add_theme_font_override("font", _font)
	_note.visible = false
	add_child(_note)
