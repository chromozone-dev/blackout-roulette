## A piece of the bar's receipt: torn off where it ends, and printed on. Everything's as wide as the paper.
extends Control

const Hud = preload("../../sdk/hud.gd")

const INK := Color(0.12, 0.08, 0.07)
const FAINT := Color(0.12, 0.08, 0.07, 0.95)
const BARE := Color(0.84, 0.74, 0.60) # the paper, inside something printed solid
const MARGIN := 13.0
const TOOTH := Vector2(6, 4)
const TILE := Vector2(232, 512) # assets/src/paper_texture.py

static var _paper: Texture2D

var torn_below := false
var goes_on := false # there's more of it above: nothing's torn there


func _init(wide: float, assets: String) -> void:
	size.x = wide
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if _paper == null:
		var image := Image.load_from_file(assets.path_join("paper.png"))
		if image != null:
			_paper = ImageTexture.create_from_image(image)


func _draw() -> void:
	var edge := PackedVector2Array()
	var teeth := int(size.x / TOOTH.x)
	for i in teeth + 1:
		edge.append(Vector2(size.x * i / teeth, 0.0 if goes_on else TOOTH.y * (i % 2)))
	for i in teeth + 1:
		edge.append(Vector2(size.x * (teeth - i) / teeth, size.y - (TOOTH.y * (i % 2) if torn_below else 0.0)))
	draw_set_transform(Vector2(4, 4))
	draw_colored_polygon(edge, Color(0, 0, 0, 0.5))
	draw_set_transform(Vector2.ZERO)
	var on_paper := PackedVector2Array()
	for p in edge:
		on_paper.append(Vector2(p.x / maxf(size.x, TILE.x), p.y / TILE.y))
	draw_polygon(edge, PackedColorArray([Color.WHITE if _paper != null else Color(0.62, 0.55, 0.45)]), on_paper, _paper)


# --- Printing: each says how far down it got ---------------------------------------------------------------------

func words(text: String, size_px: int, y: float, color := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> float:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", Hud.font())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 0)
	l.position = Vector2(MARGIN, y)
	l.size.x = size.x - MARGIN * 2
	add_child(l)
	return y + Hud.font().get_multiline_string_size(text, align, l.size.x, size_px).y


func line(y: float) -> float:
	var dashes := ""
	while Hud.font().get_string_size(dashes + "--", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x < size.x - MARGIN * 2:
		dashes += "-"
	return words(dashes, 12, y, Color(INK, 0.6))


## "RAM ........ 4 SIPS", on two lines if it doesn't fit on one. `you`: solid, with the paper showing through.
func entry(who: String, what: String, size_px: int, y: float, you := false) -> float:
	var ink := BARE if you else INK
	var one := dotted(who, what, size.x - MARGIN * 2, size_px)
	var solid := ColorRect.new()
	solid.color = INK if you else Color.TRANSPARENT
	solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	solid.position = Vector2(MARGIN - 5, y - 1)
	add_child(solid)
	var to: float
	if one != "":
		to = words(one, size_px, y, ink, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		to = words(what, size_px, words(who, size_px, y, ink, HORIZONTAL_ALIGNMENT_LEFT), ink, HORIZONTAL_ALIGNMENT_RIGHT)
	solid.size = Vector2(size.x - MARGIN * 2 + 10, to - y + 2)
	return to + 4


## Filled up with dots to be this wide, or "" if it's too much.
static func dotted(left: String, right: String, wide: float, size_px: int) -> String:
	var dots := "."
	if _wide("%s %s %s" % [left, dots, right], size_px) > wide:
		return ""
	while _wide("%s %s. %s" % [left, dots, right], size_px) <= wide:
		dots += "."
	return "%s %s %s" % [left, dots, right]


static func _wide(text: String, size_px: int) -> float:
	return Hud.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
