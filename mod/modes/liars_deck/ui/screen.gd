## The screen in a hand: whose table it is and the last claim (table_corner.gd), and your move when it's up to you: which cards,
## or who to shoot. That's all: how many cards someone has and what their gun's at is there to see (../table/felt.gd). This
## says which cards are picked, from what seen.gd knows; whether that's allowed is up to the host.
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
const TableCorner = preload("table_corner.gd")

const PICK := "PICK UP TO THREE"
const SIZE_VERDICT := 18

var fan = null             # ../table/fan.gd: yours, to see what's clicked
var order := func(sockets: Array) -> Array: return sockets # who's on your left first

var _seen := Seen.new()
var _at := -1              # who you're about to shoot
var _aimed := false        # you've picked

var _corner: TableCorner
var _buttons: HBoxContainer
var _play: Choice
var _liar: Choice
var _targets: HBoxContainer
var _fire: Choice
var _hint: Label
var _verdict: Label


## `model`: the cards'.
func _init(model: String) -> void:
	super()
	_corner = TableCorner.new(model)
	add_child(_corner)
	_buttons = _moves()
	_play = Choice.new("", "", _choose_play)
	_buttons.add_child(_play)
	_liar = Choice.new("", "L", _choose_liar, LIAR)
	_buttons.add_child(_liar)
	_targets = _moves()
	_fire = Choice.new("FIRE", "ENTER", _choose_fire, LIAR)
	_hint = _across(Hud.SIZE_DETAIL, Hud.TEXT, -88)
	_verdict = _across(SIZE_VERDICT, Color.WHITE, -58)


func _exit_tree() -> void:
	if _fire.get_parent() == null:
		_fire.free()


# --- What it shows ---------------------------------------------------------------------------------------------------

func hide_all() -> void:
	super()
	_at = -1
	_aimed = false
	for c in [_corner, _buttons, _targets, _hint, _verdict]:
		c.hide()


## New cards are coming.
func dealing(seen: Seen) -> void:
	hide_all()
	_seen = seen


## They're being dealt: this is what the hand's about.
func show_table(rank: int) -> void:
	_corner.ask_for(rank)


## They say it.
func show_claim(player: int, count: int) -> void:
	_corner.claim(_name(player), player == _seen.me, count, _seen.rank)


## Whose turn it is you see: you're looking at them.
func show_turn(seen: Seen) -> void:
	_seen = seen
	_verdict.hide()
	_ask()


## Someone's had enough.
func show_call() -> void:
	_asking = false
	_buttons.hide()
	_hint.hide()


## The cards have been turned over.
func show_verdict(call: Dictionary) -> void:
	_verdict.text = _what_now(call)
	_verdict.add_theme_color_override("font_color", {Hand.TRUE: Color.WHITE, Hand.LIE: LIAR}.get(call.verdict, Hud.YOU))
	_verdict.show()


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
	_verdict.hide()
	_corner.hide()
	_asking = seen.my_shot() and not _aimed
	_buttons.hide()
	_targets.visible = _asking
	_hint.visible = not seen.aiming.is_empty()
	if _asking:
		_offer(order.call(seen.others()))
	else:
		var waiting: Array = seen.aiming.filter(func(s): return s != seen.me).map(_name)
		_hint.text = "WAITING FOR %s" % ", ".join(waiting) if not waiting.is_empty() else ""


func _offer(others: Array) -> void:
	if _targets.get_child_count() == others.size() + 1: # they're there already
		return
	for c in _targets.get_children():
		_targets.remove_child(c)
		if c != _fire:
			c.queue_free()
	for s in others:
		var b := Choice.new(_name(s), "", _look.bind(s))
		b.set_meta("socket", s)
		_targets.add_child(b)
	_targets.add_child(_fire)
	_hint.text = "SHOOT WHO?"
	_look(others[(others.size() - 1) / 2]) # who's across


## The guns are about to go off.
func show_nothing() -> void:
	_asking = false
	for c in [_corner, _buttons, _targets, _hint, _verdict]:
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
	_targets.hide()
	_buttons.visible = _asking
	_hint.visible = _asking
	if not _asking:
		return
	var last := _seen.standing()
	_liar.visible = not last.is_empty()
	_liar.text = "CALL %s A LIAR" % _name(last.player) if _liar.visible else ""
	_play.visible = not _seen.must_call()
	_hint.text = "NOBODY ELSE HAS CARDS: CALL IT" if _seen.must_call() else ""
	update_picks()


func _chosen() -> Array:
	return fan.chosen if is_instance_valid(fan) else []


## What's been picked has changed.
func update_picks() -> void:
	var which := _chosen()
	_play.disabled = _seen.refusal(which) != ""
	_play.text = PICK if which.is_empty() else "PLAY %s" % Cards.claim(which.size(), _seen.rank)
	_play.key = "1 - 5" if which.is_empty() else "ENTER"
	_play.add_theme_color_override("font_disabled_color", Hud.TEXT if which.is_empty() else Color(Hud.DIM, 0.6))


## Picking another one says why that won't do, if it won't.
func _pick(card: int) -> void:
	if card < 0 or card >= _seen.mine.size() or _seen.must_call():
		return
	picked.emit(card)
	update_picks()
	var why := _seen.refusal(_chosen())
	_hint.text = why.to_upper() if why == Hand.ON_ITS_OWN else ""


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
	for c in [_buttons, _targets, _hint]:
		c.hide()
	chosen.emit(move)


# --- Your shot -------------------------------------------------------------------------------------------------------------

func _look(socket: int) -> void:
	if not _asking:
		return
	_at = socket
	for b in _targets.get_children():
		if b != _fire:
			b.picked = b.get_meta("socket") == socket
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
	if camera == null or _buttons.get_children().any(func(b): return b.visible and b.get_global_rect().has_point(event.position)):
		return false
	var card: int = fan.at(camera, event.position)
	if event is InputEventMouseMotion:
		pointed.emit(card)
		return false
	if card < 0 or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return false
	_pick(card)
	return true
