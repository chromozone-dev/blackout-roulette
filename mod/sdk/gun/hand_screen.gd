## A screen over a game played in hands (hand_mode.gd): your move, and what everyone knows. Extend it. It shows and says
## what was picked; whether that's allowed is up to the host.
extends CanvasLayer

signal chosen(move: Dictionary) # for the dealer's play()

const Hud = preload("../hud.gd")
const Choice = preload("../choice.gd")

const MARGIN := 14.0
const BELOW := 22.0  # from the edge: your move is under the table's, where there's nothing to see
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


## Your move: a row at the bottom.
func _moves() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -BELOW + 14
	row.offset_top = row.offset_bottom - Choice.HIGH
	add_child(row)
	return row


## Words across the screen, so far from its top (or, below 0, its bottom).
func _across(size: int, color: Color, y: float) -> Label:
	var l := _plain("", size, color)
	l.set_anchors_preset(Control.PRESET_TOP_WIDE if y >= 0 else Control.PRESET_BOTTOM_WIDE)
	l.offset_top = y
	add_child(l)
	return l


## The black strip the game talks on, around the middle of the screen's `down` (0 to 1). It's as big as what's put in its
## first child.
func _strip(down: float) -> PanelContainer:
	var black := StyleBoxFlat.new()
	black.bg_color = Color.BLACK
	black.set_content_margin_all(8)
	black.content_margin_left = 18
	black.content_margin_right = 18
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", black)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = down
	p.anchor_bottom = down
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	p.add_child(box)
	return p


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
	var l := Hud.caption(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l
