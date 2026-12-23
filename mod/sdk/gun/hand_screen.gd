## A screen over a game played in hands (hand_mode.gd): your move, and what everyone knows. Extend it. It shows and says
## what was picked; whether that's allowed is up to the host.
extends CanvasLayer

signal chosen(move: Dictionary) # for the dealer's play()

const Hud = preload("../hud.gd")

const MARGIN := 10.0
const LONGEST_NAME := 12 # Steam's go to 32
const RED := Color(0.86, 0.12, 0.08)
const LIAR := Color(1.0, 0.45, 0.38) # on a button

var name_of := func(socket: int) -> String: return "SEAT %d" % socket

var _asking := false # it's up to you, and you haven't picked yet


func _init() -> void:
	layer = 88
	add_to_group(Hud.SCREENS)


func hide_all() -> void:
	_asking = false


func asking() -> bool:
	return _asking


## True if it was for us.
func input(_event: InputEvent) -> bool:
	return false


## What to click for this move, in this order (testing).
func buttons_for(_move: Dictionary) -> Array:
	return []


func _name_unless_you(socket: int, me: int) -> String:
	if socket == me and socket >= 0:
		return "YOU"
	var all := String(name_of.call(socket)).to_upper()
	return all if all.length() <= LONGEST_NAME else all.left(LONGEST_NAME - 2).strip_edges() + ".."


## Once what's in a box has changed: shows it again, which is when it's really measured. Or Godot 4.1 can leave it too
## small, with everything sticking out. A box that's hidden in the same frame as something in it (the host calls
## someone a liar) still remembers its old size as the last one, and takes going back to that for no change at all.
func _fit(box: PanelContainer) -> void:
	if box.visible:
		box.hide()
		box.show()


# --- The pieces ------------------------------------------------------------------------------------------------------

func _row(parent: Node, apart: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", apart)
	parent.add_child(row)
	return row


static func _gap(wide: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = wide
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func _plain(text: String, size: int, color: Color) -> Label:
	var l := Hud.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func _button(text: String, wide: float, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(wide, 36)
	b.focus_mode = Control.FOCUS_NONE # Enter and the arrows are ours
	b.add_theme_font_override("font", Hud.font())
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Hud.TEXT)
	b.add_theme_color_override("font_hover_color", Hud.YOU)
	b.add_theme_color_override("font_disabled_color", Color(Hud.DIM, 0.35))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var look := StyleBoxFlat.new()
		look.bg_color = {"normal": Color(0.13, 0.05, 0.04), "hover": Color(0.24, 0.07, 0.05), "pressed": Color(0.34, 0.1, 0.06), "disabled": Color(0.07, 0.05, 0.05)}[state]
		look.border_color = Hud.EDGE if state != "disabled" else Color(Hud.EDGE, 0.3)
		look.set_border_width_all(1)
		look.set_content_margin_all(4)
		b.add_theme_stylebox_override(state, look)
	b.pressed.connect(what)
	return b
