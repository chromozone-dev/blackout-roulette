## Something to pick on screen, drawn like the game does it: bare words, corners around what you're on, and the key for
## it underneath.
extends Button

const Hud = preload("hud.gd")

const HIGH := 44.0
const BESIDE := 9.0    # from the words to the corners
const LEG := Vector2(9, 8)

var key := "":         # "ENTER"
	set(v):
		key = v
		queue_redraw()
var picked := false:   # settled on, wherever the mouse is: gold corners
	set(v):
		picked = v
		queue_redraw()


func _init(words: String, key_for_it: String, what: Callable, color := Color.WHITE, size_px := 20) -> void:
	text = words
	key = key_for_it
	focus_mode = Control.FOCUS_NONE # Enter and the arrows are ours
	size_flags_vertical = Control.SIZE_SHRINK_END
	custom_minimum_size.y = HIGH
	add_theme_font_override("font", Hud.font())
	add_theme_font_size_override("font_size", size_px)
	add_theme_constant_override("outline_size", Hud.OUTLINE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, color)
	add_theme_color_override("font_disabled_color", Color(Hud.DIM, 0.75))
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = BESIDE
	bare.content_margin_right = BESIDE
	bare.content_margin_bottom = 16
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, bare)
	pressed.connect(what)


func _draw() -> void:
	if key != "":
		var wide := Hud.font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SIZE_KEY).x
		var at := Vector2((size.x - wide) / 2, size.y - 2)
		draw_string_outline(Hud.font(), at, key, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SIZE_KEY, 4, Color.BLACK)
		draw_string(Hud.font(), at, key, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SIZE_KEY, Color(Hud.TEXT, 0.5 if disabled else 0.85))
	if not disabled and (picked or is_hovered()):
		corners(self, Rect2(0, 0, size.x, size.y - 14), Hud.YOU if picked else Color.WHITE)


## The game has them around everything you can pick with a controller.
static func corners(on: CanvasItem, r: Rect2, color := Color.WHITE) -> void:
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p: Vector2 = r.position + r.size * c
		var inwards: Vector2 = Vector2.ONE - c * 2.0
		on.draw_polyline(PackedVector2Array([p + Vector2(LEG.x * inwards.x, 0), p, p + Vector2(0, LEG.y * inwards.y)]), color, 2.0)
