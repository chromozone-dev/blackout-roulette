## One side of a die, drawn flat for the screen: pips, or the skull that's wild. A 0 is one you can't see now. Click it
## if it's one to pick.
extends Control

signal pressed

const BONE := Color(0.86, 0.80, 0.68)
const INK := Color(0.10, 0.07, 0.06)
const EDGE := Color(0.42, 0.34, 0.26)
const UNSEEN := Color(0.13, 0.11, 0.10)
const LIT := Color(1.0, 0.72, 0.18)
## Where the pips are, from -1 to 1.
const PIPS := {
	2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}

var value := 1:
	set(v):
		value = v
		queue_redraw()
var lit := false:      # it counts, or it's the one picked
	set(v):
		lit = v
		queue_redraw()
var pickable := false: # with the mouse
	set(v):
		pickable = v
		mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
var off := false:      # can't be picked now
	set(v):
		off = v
		modulate.a = 0.28 if v else 1.0


func _init(size_px := 30.0, shows := 1) -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	value = shows


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and pickable and not off:
		accept_event()
		pressed.emit()


func _draw() -> void:
	var w := minf(size.x, size.y)
	var body := StyleBoxFlat.new()
	body.bg_color = BONE if value > 0 else UNSEEN
	body.border_color = LIT if lit else EDGE
	body.set_border_width_all(3 if lit else 2)
	body.set_corner_radius_all(int(w * 0.16))
	draw_style_box(body, Rect2(Vector2.ZERO, Vector2(w, w)))
	var middle := Vector2(w, w) / 2.0
	if value == 1:
		_skull(middle, w)
		return
	for p in PIPS.get(value, []):
		draw_circle(middle + p * w * 0.25, w * 0.095, INK)


func _skull(c: Vector2, w: float) -> void:
	draw_circle(c - Vector2(0, w * 0.07), w * 0.27, INK)
	draw_rect(Rect2(c + Vector2(-w * 0.15, w * 0.08), Vector2(w * 0.30, w * 0.22)), INK)
	for side in [-1, 1]:
		draw_circle(c + Vector2(side * w * 0.115, -w * 0.05), w * 0.075, BONE)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, w * 0.04), c + Vector2(w * 0.04, w * 0.12), c + Vector2(-w * 0.04, w * 0.12)]), BONE)
	for x in [-0.05, 0.05]:
		draw_line(c + Vector2(x * w, w * 0.19), c + Vector2(x * w, w * 0.30), BONE, maxf(1.0, w * 0.03))
