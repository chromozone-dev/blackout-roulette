## One of your items, to pick where it lies on the table: brackets around it, and its name and key underneath.
extends "../../../sdk/choice.gd"

const WORDS := 30.0   # high: the name, and the key under it
const AROUND := 3.0


func _init(words: String, key_for_it: String, what: Callable) -> void:
	super(words, key_for_it, what, Hud.TEXT, Hud.SIZE_NOTE)
	hide()


## `thing`: where that is on the screen now. Empty: nowhere.
func put_over(thing: Rect2) -> void:
	visible = thing.has_area()
	if not visible:
		return
	var wide := maxf(thing.size.x + AROUND * 2.0, get_minimum_size().x)
	var tall := thing.size.y + AROUND + WORDS
	get_theme_stylebox("normal").content_margin_top = tall - WORDS # so the name's at the bottom
	size = Vector2(wide, tall)
	position = Vector2(thing.get_center().x - wide / 2.0, thing.position.y - AROUND)
