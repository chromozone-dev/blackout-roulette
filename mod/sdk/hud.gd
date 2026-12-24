## Cards and notes on screen, for the mod and its mutations, and the look they share: the game's own, bare white words with
## nothing around them. Never takes mouse input; never blocks the game.
extends CanvasLayer

## A card has come up (its id). For testing.
signal card_shown(id: String)

const FONT_PATH := "res://fonts/fake receipt.otf"
const SOUND_PATH := "res://multiplayer/audio/misc audio/mp_info change beep.ogg"
const LAYER := 90
const SCREENS := "blackout screens" # the group of everything we draw over a match: session.gd hides it under the game's menu
const BG := Color(0.03, 0.03, 0.03, 0.88)
const TEXT := Color(0.93, 0.90, 0.84)
const DIM := Color(0.62, 0.60, 0.56)
const YOU := Color(1.0, 0.72, 0.18)
## The game renders at 960x540 and scales up, so sizes are for 540p.
const CARDS_FROM := 0.26 # of the way across, at the top: what's always there keeps left of it
const SIZE_TITLE := 26
const SIZE_DETAIL := 14
const SIZE_LINE := 17
const NOTE_TOP := -60.0
const NOTE_BOTTOM := -12.0
const SIDES := 236.0       # of the screen's bottom, where a mutation or gamemode has things of its own
const SIZE_NOTE := 13
const SIZE_KEY := 11
const OUTLINE := 6 # around words with nothing behind them

var _queue: Array = []
var _busy := false
var _card: VBoxContainer
var _note: Label
var _note_fade: Tween
var _hint: Label
var _beep: AudioStreamPlayer


func _ready() -> void:
	layer = LAYER
	add_to_group(SCREENS)
	_beep = AudioStreamPlayer.new()
	if ResourceLoader.exists(SOUND_PATH):
		_beep.stream = load(SOUND_PATH)
	_beep.volume_db = -4.0
	add_child(_beep)
	_card = VBoxContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_constant_override("separation", 0)
	_card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_card.offset_top = 8
	_card.visible = false
	add_child(_card)
	_note = caption("", SIZE_NOTE, TEXT)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_note.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_note.offset_left = SIDES
	_note.offset_right = -SIDES
	lift_notes(0.0)
	_note.visible = false
	add_child(_note)
	_hint = caption("", SIZE_NOTE, DIM)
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
	_note.visible = false


## A card at the top, after the ones before it: {id, title, detail, lines: [{text, you: it's about you}]}.
func show_card(card: Dictionary) -> void:
	_queue.append(card)
	if not _busy:
		_drain()


## A line at the bottom. A new one replaces the last.
func show_note(text: String, seconds: float = 6.0) -> void:
	_note.text = text
	_note.visible = true
	_note.modulate.a = 1.0
	if _note_fade != null:
		_note_fade.kill() # an older note's fade would take this one down early
	_note_fade = create_tween()
	_note_fade.tween_interval(seconds)
	_note_fade.tween_property(_note, "modulate:a", 0.0, 0.8)
	_note_fade.tween_callback(func(): _note.visible = false)


## Above whatever a gamemode has down there: so many pixels up, 0 for back where they were.
func lift_notes(pixels: float) -> void:
	_note.offset_top = NOTE_TOP - pixels
	_note.offset_bottom = NOTE_BOTTOM - pixels


## It's no use any more, if it's still there.
func drop_note(text: String) -> void:
	if _note.text == text:
		_note.visible = false


## A standing line in the bottom-left corner ("" hides it).
func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


func _drain() -> void:
	_busy = true
	while not _queue.is_empty():
		var card: Dictionary = _queue.pop_front()
		_fill(card)
		_card.visible = true
		_card.modulate.a = 0.0
		_beep.play()
		var t := create_tween()
		t.tween_property(_card, "modulate:a", 1.0, 0.15)
		await t.finished
		card_shown.emit(String(card.get("id", "")))
		await get_tree().create_timer(3.4 + 0.5 * card.get("lines", []).size(), true).timeout
		t = create_tween()
		t.tween_property(_card, "modulate:a", 0.0, 0.3)
		await t.finished
		_card.visible = false
	_busy = false


func _fill(card: Dictionary) -> void:
	for c in _card.get_children():
		c.queue_free()
	_card.add_child(caption(String(card.title), SIZE_TITLE, Color.WHITE))
	if String(card.get("detail", "")) != "":
		_card.add_child(caption(card.detail, SIZE_DETAIL, TEXT))
	for line in card.get("lines", []):
		_card.add_child(caption(line.text, SIZE_LINE, YOU if line.get("you", false) else Color.WHITE))


# --- The look ---------------------------------------------------------------------------------------------

static func font() -> Font:
	return load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font


static func label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font())
	return l


## Words with nothing behind them, so with a black edge.
static func caption(text: String, size: int, color := Color.WHITE) -> Label:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", OUTLINE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("line_spacing", 0)
	return l
