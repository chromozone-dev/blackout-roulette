## The screen in a hand: whose table it is and what was just played, and your move when it's up to you: which cards, or who
## to shoot. That's all: how many cards someone has, and what their gun's at, is there to see (../table/felt.gd). This says
## which cards are picked, from what seen.gd knows; whether that's allowed is up to the host.
##
## With the mouse, the keys (1 to 5, Enter to play or fire, L for liar, the arrows to pick someone) or a controller (its pad,
## X to pick a card, A, Y).
extends "../../../sdk/gun/hand_screen.gd"

signal picked(card: int)    # up it goes, or back in
signal pointed(card: int)   # with a controller, or the mouse is on it
signal looked(socket: int)  # at who you may shoot

const Seen = preload("../rules/seen.gd")
const Cards = preload("../rules/cards.gd")
const Hand = preload("../rules/hand.gd")
const Round = preload("../rules/round.gd")
const Guns = preload("../rules/guns.gd")

const KEYS := "1-5: PICK UP TO THREE  ·  ENTER: PLAY  ·  L: LIAR"
const KEYS_FIRST := "1-5: PICK UP TO THREE  ·  ENTER: PLAY"
const KEYS_AIM := "ARROWS: PICK  ·  ENTER: FIRE"
const SIZE_RANK := 22
const SMALLEST := 9
const WIDEST := 960 * Hud.CARDS_FROM - MARGIN - 28.0 # the corner's text: a drink card starts next to it

var fan = null             # ../table/fan.gd: yours, to see what's clicked
var order := func(sockets: Array) -> Array: return sockets # who's on your left first

var _seen := Seen.new()
var _at := -1              # who you're about to shoot
var _aimed := false        # you've picked

var _top: PanelContainer
var _rank: Label
var _last: Label
var _bottom: PanelContainer
var _buttons: HBoxContainer
var _play: Button
var _liar: Button
var _targets: HBoxContainer
var _fire: Button
var _hint: Label
var _result: PanelContainer
var _turned: Label
var _verdict: Label


func _init() -> void:
	super()
	_top = Hud.panel(0.0, 0.0, MARGIN) # in the corner, and narrow: the middle's for whoever you look at, and for drinks
	_top.anchor_right = 0.0
	_top.offset_left = MARGIN
	_top.offset_right = MARGIN
	_top.grow_horizontal = Control.GROW_DIRECTION_END
	var box: VBoxContainer = _top.get_child(0)
	box.add_theme_constant_override("separation", 1)
	_rank = _plain("", SIZE_RANK, Hud.TEXT)
	box.add_child(_rank)
	_last = _plain("", Hud.SIZE_DETAIL, Hud.YOU)
	box.add_child(_last)
	add_child(_top)

	_bottom = Hud.panel(0.5, 1.0, -MARGIN)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box = _bottom.get_child(0)
	box.add_theme_constant_override("separation", 5)
	_buttons = _row(box, 8)
	_play = _button("", 190, _choose_play)
	_buttons.add_child(_play)
	_liar = _button("LIAR!", 100, _choose_liar)
	_liar.add_theme_color_override("font_color", LIAR)
	_buttons.add_child(_liar)
	_targets = _row(box, 8)
	_fire = _button("FIRE", 90, _choose_fire)
	_fire.add_theme_color_override("font_color", LIAR)
	_hint = Hud.label("", Hud.SIZE_NOTE, Hud.DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(_hint)
	add_child(_bottom)

	_result = Hud.panel(0.5, 1.0, -46)
	_result.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box = _result.get_child(0)
	box.add_theme_constant_override("separation", 0)
	_turned = _plain("", Hud.SIZE_TITLE, Hud.TEXT)
	box.add_child(_turned)
	_verdict = _plain("", Hud.SIZE_DETAIL, Hud.DIM)
	box.add_child(_verdict)
	add_child(_result)


func _exit_tree() -> void:
	if _fire.get_parent() == null:
		_fire.free()


# --- What it shows ---------------------------------------------------------------------------------------------------

func hide_all() -> void:
	super()
	_at = -1
	_aimed = false
	for c in [_top, _bottom, _result]:
		c.hide()


## New cards are coming.
func dealing(seen: Seen) -> void:
	hide_all()
	_seen = seen


## The play that stands. Whose turn it is you see: you're looking at them.
func show_turn(seen: Seen) -> void:
	_seen = seen
	_result.hide()
	var last := seen.standing()
	_top.show()
	_say(_rank, "%s'S TABLE" % Cards.title(seen.rank), SIZE_RANK)
	if last.is_empty():
		_say(_last, "YOU OPEN" if seen.my_turn() else "%s OPENS" % _name(seen.turn), Hud.SIZE_DETAIL)
	else:
		_say(_last, "%s PLAYED %s" % [_name(last.player), Cards.NUMBERS[last.count]], Hud.SIZE_DETAIL)
	_fit(_top)
	_ask()


## As big as that, or as small as it takes to stay in the corner.
func _say(label: Label, text: String, size: int) -> void:
	label.text = text
	while size > SMALLEST and Hud.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > WIDEST:
		size -= 1
	label.add_theme_font_size_override("font_size", size)


## Someone's had enough.
func show_call() -> void:
	_asking = false
	_top.hide()
	_bottom.hide()


## The cards have been turned over.
func show_verdict(call: Dictionary) -> void:
	var cards: Array = call.cards
	_turned.text = " · ".join(cards.map(func(c): return Cards.title(c)))
	_turned.add_theme_color_override("font_color", {Hand.TRUE: Hud.TEXT, Hand.LIE: RED}.get(call.verdict, Hud.YOU))
	_verdict.text = _what_now(call)
	_result.show()
	_fit(_result)


func _what_now(call: Dictionary) -> String:
	match call.verdict:
		Hand.CHAOS: return "EVERYONE PICKS SOMEONE, AND YOU ALL FIRE AT ONCE."
		Hand.MASTER: return "%s WHO TO SHOOT." % ("YOU PICK" if call.player == _seen.me else "%s PICKS" % _name(call.player))
	var who: int = call.shooters[0]
	return "%s %s ON %s." % ["IT WAS A LIE." if call.verdict == Hand.LIE else "IT WAS TRUE.",
		"YOU PULL THE TRIGGER" if who == _seen.me else "%s PULLS THE TRIGGER" % _name(who), "YOURSELF" if who == _seen.me else "THEMSELVES"]


## Whoever has a shot picks who it's for.
func show_aiming(seen: Seen) -> void:
	_seen = seen
	_result.hide()
	_asking = seen.my_shot() and not _aimed
	_bottom.visible = not seen.aiming.is_empty()
	_buttons.hide()
	_targets.visible = _asking
	if _asking:
		_offer(order.call(seen.others()))
	else:
		var waiting: Array = seen.aiming.filter(func(s): return s != seen.me).map(_name)
		_hint.text = "WAITING FOR %s" % ", ".join(waiting) if not waiting.is_empty() else ""
	_fit(_bottom)


func _offer(others: Array) -> void:
	if _targets.get_child_count() == others.size() + 1: # they're there already
		return
	for c in _targets.get_children():
		_targets.remove_child(c)
		if c != _fire:
			c.queue_free()
	for s in others:
		var b := _button(_name(s), 90, _look.bind(s))
		b.set_meta("socket", s)
		_targets.add_child(b)
	_targets.add_child(_fire)
	var clicked := Guns.count(int(_seen.clicks.get(_seen.me, 0)))
	_hint.text = "  ·  ".join(["SHOOT WHO?"] + (["YOUR GUN: %s" % clicked] if clicked != "" else []) + [KEYS_AIM])
	_look(others[(others.size() - 1) / 2]) # who's across


## The guns are about to go off.
func show_nothing() -> void:
	_asking = false
	for c in [_top, _bottom, _result]:
		c.hide()


## The host wouldn't have it.
func refuse(why: String) -> void:
	if _seen.my_turn():
		_ask()
		_hint.text = why.to_upper()
	elif _seen.my_shot():
		_aimed = false
		show_aiming(_seen)


func _name(socket: int) -> String:
	return _name_unless_you(socket, _seen.me)


# --- Your cards ----------------------------------------------------------------------------------------------------------

func _ask() -> void:
	_asking = _seen.my_turn()
	_bottom.visible = _asking
	_buttons.show()
	_targets.hide()
	if not _asking:
		return
	_liar.visible = not _seen.standing().is_empty()
	_hint.text = "NOBODY ELSE HAS CARDS: CALL IT" if _seen.must_call() else KEYS if _liar.visible else KEYS_FIRST
	update_picks()
	_fit(_bottom)


func _chosen() -> Array:
	return fan.chosen if is_instance_valid(fan) else []


## What's been picked has changed.
func update_picks() -> void:
	var which := _chosen()
	_play.disabled = _seen.refusal(which) != ""
	_play.text = "PLAY" if which.is_empty() else "PLAY %s" % Cards.claim(which.size(), _seen.rank)


## Picking another one says why that won't do, if it won't.
func _pick(card: int) -> void:
	if card < 0 or card >= _seen.mine.size() or _seen.must_call():
		return
	picked.emit(card)
	update_picks()
	var why := _seen.refusal(_chosen())
	_hint.text = why.to_upper() if why == Hand.ON_ITS_OWN else KEYS if _liar.visible else KEYS_FIRST


func _choose_play() -> void:
	if not _play.disabled:
		var which := _chosen().duplicate()
		which.sort() # which one you thought of first is yours to know
		_choose({"move": Hand.PLAY, "cards": which})


func _choose_liar() -> void:
	if _liar.visible:
		_choose({"move": Hand.LIAR})


func _choose(move: Dictionary) -> void:
	if not _asking:
		return
	_asking = false
	_bottom.hide()
	chosen.emit(move)


# --- Your shot -------------------------------------------------------------------------------------------------------------

func _look(socket: int) -> void:
	if not _asking:
		return
	_at = socket
	for b in _targets.get_children():
		if b != _fire:
			b.add_theme_color_override("font_color", Hud.YOU if b.get_meta("socket") == socket else Hud.TEXT)
	looked.emit(socket)


func _next(by: int) -> void:
	var others: Array = order.call(_seen.others())
	_look(others[clampi(others.find(_at) + by, 0, others.size() - 1)])


func _choose_fire() -> void:
	if _asking and _at >= 0:
		_aimed = true
		_choose({"move": Round.AIM, "at": _at})


# --- Keys ------------------------------------------------------------------------------------------------------------------

## What to click for this move, in this order (testing).
func buttons_for(move: Dictionary) -> Array:
	match move.move:
		Hand.LIAR: return [_liar]
		Round.AIM: return _targets.get_children().filter(func(b): return b != _fire and b.get_meta("socket") == move.at) + [_fire]
	return [_play]


## True if it was for us.
func input(event: InputEvent) -> bool:
	if not _asking:
		return false
	var aiming: bool = _targets.visible
	if event is InputEventMouse and not aiming and is_instance_valid(fan):
		return _mouse(event)
	if not event.is_pressed() or event.is_echo() or not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	var key: int = event.physical_keycode if event is InputEventKey else KEY_NONE
	var button: int = event.button_index if event is InputEventJoypadButton else JOY_BUTTON_INVALID
	if event.is_action("ui_left") or key == KEY_A:
		_step(-1, aiming)
	elif event.is_action("ui_right") or key == KEY_D:
		_step(1, aiming)
	elif key in [KEY_ENTER, KEY_KP_ENTER] or button == JOY_BUTTON_A:
		if aiming:
			_choose_fire()
		else:
			_choose_play()
	elif aiming:
		return false
	elif key >= KEY_1 and key <= KEY_5:
		_pick(key - KEY_1)
	elif key in [KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_SPACE] or button == JOY_BUTTON_X:
		if is_instance_valid(fan) and fan.pointed >= 0:
			_pick(fan.pointed)
	elif key == KEY_L or button == JOY_BUTTON_Y:
		_choose_liar()
	else:
		return false
	return true


func _step(by: int, aiming: bool) -> void:
	if aiming:
		_next(by)
	elif is_instance_valid(fan) and not _seen.mine.is_empty():
		pointed.emit(posmod(fan.pointed + by, _seen.mine.size()) if fan.pointed >= 0 else 0 if by > 0 else _seen.mine.size() - 1)


## On your cards. The buttons have their own.
func _mouse(event: InputEventMouse) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _bottom.get_global_rect().has_point(event.position):
		return false
	var card: int = fan.at(camera, event.position)
	if event is InputEventMouseMotion:
		pointed.emit(card)
		return false
	if card < 0 or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return false
	_pick(card)
	return true
