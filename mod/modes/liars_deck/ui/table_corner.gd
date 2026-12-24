## Whose table it is and what was claimed last, in the screen's top left corner: the card that's asked for, and words next
## to it. The same card as in your hand, from its model. There from the deal until the guns come up.
extends Control

const Hud = preload("../../../sdk/hud.gd")
const Model = preload("../../../sdk/fx/model.gd")
const Cards = preload("../rules/cards.gd")

const AT := Vector2(14, 6)
const CARD := Vector2i(52, 73)       # any lower and it hides someone's clicks (tally.gd), when you look to your right
const BACK := "back"
const CUT := 3                       # of its corners
const FADED := [1.08, 1.1, 0.55]     # brightness, contrast, saturation: the game takes the colour out of the ones in your hand
const WORDS := 11.0                  # from the card to them
const WIDEST := 960 * Hud.CARDS_FROM - AT.x - CARD.x - WORDS # or they'd be in the middle, where drinks and the match's name are
const SMALLEST := 9
const SIZES := {"table": 21, "who": 14, "claim": 21}
const NOTHING := "NO CLAIMS YET"

## Seconds.
const TURN := 0.42
const FLASH := 0.5

var _pictures := {}                  # a card's name -> what it looks like
var _box := VBoxContainer.new()
var _words := {}
var _rank := Cards.ACE
var _dealt := TURN                   # seconds since it began to turn over
var _said := FLASH                   # and since the last claim


## `model`: the cards', all of it.
func _init(model: String) -> void:
	position = AT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pictures = pictures(model)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.position = Vector2(CARD.x + WORDS, 0)
	_box.size.y = CARD.y
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 0)
	for each in SIZES:
		var l := Hud.caption("", SIZES[each], Hud.TEXT if each == "who" else Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_words[each] = l
		_box.add_child(l)
	add_child(_box)


## {name: ImageTexture} of every card's front and of the back they share, cut from the model's own picture.
static func pictures(model: String) -> Dictionary:
	var out := {}
	var meshes := Model.load_meshes(model)
	for card in meshes:
		for side in {card: 1.0} if not out.is_empty() else {card: 1.0, BACK: -1.0}:
			var picture := _cut_out(meshes[card], -1.0 if side == BACK else 1.0)
			if picture != null:
				out[side] = picture
	return out


## What's painted on the side that faces this way (+Z is the front).
static func _cut_out(mesh: Mesh, facing: float) -> ImageTexture:
	var material := mesh.surface_get_material(0) as BaseMaterial3D
	var sheet: Image = material.albedo_texture.get_image() if material != null and material.albedo_texture != null else null
	if sheet == null or sheet.is_empty():
		return null
	var arrays := mesh.surface_get_arrays(0)
	var from := Vector2.INF
	var to := -Vector2.INF
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if arrays[Mesh.ARRAY_NORMAL][i].z * facing > 0.5:
			var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
			from = Vector2(minf(from.x, uv.x), minf(from.y, uv.y))
			to = Vector2(maxf(to.x, uv.x), maxf(to.y, uv.y))
	var size := Vector2(sheet.get_size())
	var card := sheet.get_region(Rect2i(Vector2i((from * size).round()), Vector2i(((to - from) * size).round())))
	card.convert(Image.FORMAT_RGBA8)
	card.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
	card.adjust_bcs(FADED[0], FADED[1], FADED[2])
	for x in CUT:
		for y in CUT - x:
			for corner in [Vector2i(x, y), Vector2i(CARD.x - 1 - x, y), Vector2i(x, CARD.y - 1 - y), Vector2i(CARD.x - 1 - x, CARD.y - 1 - y)]:
				card.set_pixelv(corner, Color.TRANSPARENT)
	return ImageTexture.create_from_image(card)


func _draw() -> void:
	var picture: Texture2D = _pictures.get(shown())
	if picture == null:
		return
	var wide := CARD.x * absf(cos(PI * _turned())) # in the middle of its turn you see its edge
	var card := Rect2((CARD.x - wide) / 2.0, 0, wide, CARD.y)
	draw_texture_rect(picture, Rect2(card.position + Vector2(3, 3), card.size), false, Color(0, 0, 0, 0.5))
	draw_texture_rect(picture, card, false)


# --- What it says ------------------------------------------------------------------------------------------------

## A new hand: the card's turned over, and it's about these.
func ask_for(rank: int) -> void:
	_rank = rank
	_dealt = 0.0
	_put("table", "%s'S TABLE" % Cards.title(rank))
	_put("who", NOTHING)
	_put("claim", "")
	_box.hide() # until you've seen the card
	queue_redraw()
	show()


## Someone's played so many as that.
func claim(who: String, you: bool, count: int, rank: int) -> void:
	_put("who", "%s %s" % [who, "CLAIM" if you else "CLAIMS"])
	_put("claim", Cards.claim(count, rank))
	_said = 0.0


## The card you see right now.
func shown() -> String:
	return BACK if _turned() < 0.5 else Cards.NAMES[_rank]


func _turned() -> float:
	return smoothstep(0.0, TURN, _dealt)


func _process(delta: float) -> void:
	if _dealt < TURN:
		_dealt += delta
		_box.visible = _dealt >= TURN
		queue_redraw()
	_said += delta
	_words.claim.modulate = Hud.YOU.lerp(Color.WHITE, clampf(_said / FLASH, 0.0, 1.0))


## As big as that, or as small as it takes to stay in the corner.
func _put(what: String, text: String) -> void:
	var l: Label = _words[what]
	var size: int = SIZES[what]
	while size > SMALLEST and Hud.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > WIDEST:
		size -= 1
	l.text = text
	l.visible = text != ""
	l.add_theme_font_size_override("font_size", size)
