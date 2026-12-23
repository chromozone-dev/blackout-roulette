## The pot (pot.gd), at the bottom right of everyone's screen. Never takes the mouse.
extends CanvasLayer

const Hud = preload("../../sdk/hud.gd")
const Drinks = preload("drinks.gd")
const Pot = preload("pot.gd")

## Seconds the amount stays lit after it changes.
const LIT := 1.2

var _pot: Pot
var _box: PanelContainer
var _amount: Label
var _lit := 0.0
var _color := Hud.DIM


## `pot`: a new one, the gamemode's. The referee has its own.
func _init(pot: Pot) -> void:
	_pot = pot
	layer = 89
	add_to_group(Hud.SCREENS)
	_box = Hud.panel(0.0, 1.0)
	_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_left = -126
	_box.offset_right = -14
	_box.offset_top = -12
	_box.offset_bottom = -12
	_box.get_child(0).add_child(Hud.label("THE POT", Hud.SIZE_NOTE, Hud.TITLE))
	_amount = Hud.label("EMPTY", Hud.SIZE_LINE, Color.WHITE)
	_box.get_child(0).add_child(_amount)
	add_child(_box)


func _process(delta: float) -> void:
	_lit = maxf(_lit - delta, 0.0)
	_amount.modulate = _color.lerp(Hud.YOU, minf(_lit * 2.0, 1.0))


## Something happened at the table. `rules`: the ones in play. The pot is gone between rounds.
func hear(event: Dictionary, rules: Dictionary) -> void:
	_pot.hear(event, rules)
	var rule: Dictionary = rules.get(Pot.RULE, {})
	if event.type == "round_won" or not rule.get("enabled", false):
		show_pot("", -1)
	else:
		show_pot(rule.kind, _pot.count(rule))


## `count` of 0: nothing in it. Less than 0: hide it.
func show_pot(kind: String, count: int) -> void:
	_box.visible = count >= 0
	var text := Drinks.label(kind, count) if count > 0 else "EMPTY"
	if text == _amount.text:
		return
	_amount.text = text
	_color = Hud.TEXT if count > 0 else Hud.DIM
	_lit = LIT
