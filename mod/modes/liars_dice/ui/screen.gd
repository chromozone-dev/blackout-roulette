## The screen in a hand: the bid that stands on top, your dice at the bottom (only while you're looking at them), and
## your move when it's your turn. It shows what seen.gd knows and says what you picked; whether that's allowed is up to
## the host.
##
## With the mouse, the keys (arrows or WASD, Enter to bid, L for liar, O for spot on) or a controller (its pad, A, Y, RB).
extends "../../../sdk/gun/hand_screen.gd"

const Seen = preload("../rules/seen.gd")
const Hand = preload("../rules/hand.gd")
const Bids = preload("../rules/bids.gd")
const DieFace = preload("die_face.gd")

const KEYS := "ONES WILD · ARROWS: PICK · ENTER: BID · L: LIAR · O: SPOT ON · E: PEEK"
const WAITING := "HOLD E: PEEK"
const SIZE_BID := 34
const GOLD := Color(0.95, 0.66, 0.14)

var _seen := Seen.new()
var _count := 1
var _face := 2
var _peeking := false

var _top: PanelContainer
var _who: Label
var _amount: Label
var _of: DieFace
var _below: Label
var _bottom: PanelContainer
var _mine: HBoxContainer
var _result: PanelContainer # the call, in the middle of the ring: no dice there
var _verdict: Label
var _claim: Label
var _claim_of: DieFace
var _found: Label
var _move: VBoxContainer
var _number: Label
var _faces := {}  # face -> DieFace
var _minus: Button
var _plus: Button
var _bid: Button
var _liar: Button
var _spot_on: Button
var _hint: Label


func _init() -> void:
	super()
	_top = Hud.panel(0.36, 0.0, MARGIN)
	var box: VBoxContainer = _top.get_child(0)
	box.add_theme_constant_override("separation", 0)
	_who = Hud.label("", Hud.SIZE_DETAIL, Hud.DIM)
	box.add_child(_who)
	var row := _row(box, 10)
	_amount = _plain("", SIZE_BID, Hud.TEXT)
	row.add_child(_amount)
	_of = DieFace.new(34)
	row.add_child(_of)
	_below = Hud.label("", Hud.SIZE_NOTE, Hud.DIM)
	box.add_child(_below)
	add_child(_top)

	_bottom = Hud.panel(0.5, 1.0, -MARGIN)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box = _bottom.get_child(0)
	box.add_theme_constant_override("separation", 6)
	_move = VBoxContainer.new()
	_move.add_theme_constant_override("separation", 6)
	box.add_child(_move)
	_build_move()
	_hint = Hud.label("", Hud.SIZE_NOTE, Hud.DIM)
	box.add_child(_hint)
	_mine = _row(box, 5)
	add_child(_bottom)

	_result = Hud.panel(0.5, 0.43)
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	box = _result.get_child(0)
	box.add_theme_constant_override("separation", 0)
	row = _row(box, 8)
	_claim = _plain("", Hud.SIZE_TITLE, Hud.TEXT)
	row.add_child(_claim)
	_claim_of = DieFace.new(30)
	row.add_child(_claim_of)
	_found = _plain("", Hud.SIZE_TITLE, Hud.YOU)
	box.add_child(_found)
	_verdict = _plain("", Hud.SIZE_DETAIL, Hud.TEXT)
	box.add_child(_verdict)
	add_child(_result)


func _build_move() -> void:
	var row := _row(_move, 6)
	_minus = _button("-", 30, _more.bind(-1))
	row.add_child(_minus)
	_number = _plain("", SIZE_BID, Hud.YOU)
	_number.custom_minimum_size.x = 46
	row.add_child(_number)
	_plus = _button("+", 30, _more.bind(1))
	row.add_child(_plus)
	row.add_child(_gap(8))
	for face in Bids.FACES:
		var d := DieFace.new(36, face)
		d.pickable = true
		d.pressed.connect(_pick.bind(face))
		_faces[face] = d
		row.add_child(d)
	row.add_child(_gap(8))
	_bid = _button("BID", 74, _choose_bid)
	row.add_child(_bid)
	_liar = _button("LIAR!", 88, _choose_liar)
	_liar.add_theme_color_override("font_color", LIAR)
	row.add_child(_liar)
	_spot_on = _button("SPOT ON", 100, _choose_spot_on)
	_spot_on.add_theme_color_override("font_color", GOLD)
	row.add_child(_spot_on)


# --- What it shows ---------------------------------------------------------------------------------------------

func hide_all() -> void:
	super()
	for c in [_top, _bottom, _result]:
		c.hide()


## Everyone's shaking: nothing to see yet.
func shaking(seen: Seen) -> void:
	hide_all()
	_seen = seen
	for c in _mine.get_children():
		_mine.remove_child(c)
		c.queue_free()
	for v in seen.mine:
		_mine.add_child(DieFace.new(30, 0))
	_peeking = false


## You look under your cup: they're only on the screen for as long as that takes.
func peek(on: bool) -> void:
	_peeking = on
	_show_mine()


func _name(socket: int) -> String:
	return _name_unless_you(socket, _seen.me)


## The bid that stands, and whose turn it is.
func show_turn(seen: Seen) -> void:
	_seen = seen
	var bid := seen.standing()
	_top.visible = seen.turn >= 0
	_amount.get_parent().visible = not bid.is_empty()
	var whose := "YOUR TURN" if seen.my_turn() else "%s'S TURN" % _name(seen.turn)
	if bid.is_empty():
		_who.text = "%s OPEN" % ("YOU" if seen.my_turn() else _name(seen.turn) + " TO")
	else:
		_who.text = "%s BID" % _name(bid.player)
		_amount.text = "%d ×" % bid.count
		_of.value = bid.face
	_below.text = "%d DICE ON THE TABLE" % seen.on_table() if bid.is_empty() else "OF %d DICE  ·  %s" % [seen.on_table(), whose]
	_bottom.visible = not seen.mine.is_empty()
	_show_mine()
	_ask()
	_fit(_top)


## Someone's had enough.
func show_call(call: Dictionary) -> void:
	_asking = false
	_top.hide()
	_bottom.hide()
	var liar: bool = call.call == Hand.LIAR
	_verdict.text = "%s %s %s." % [_name(call.caller), "CALL" if call.caller == _seen.me else "CALLS", "%s A LIAR" % _name(call.bidder) if liar else "IT SPOT ON"]
	_claim.text = "%d ×" % call.count
	_claim_of.value = call.face
	show_count(0)
	_result.show()
	_fit(_result)


## The cups come up: so many of the bid so far.
func show_count(found: int) -> void:
	_found.text = "THERE %s %d" % ["IS" if found == 1 else "ARE", found]
	_fit(_result)


## And that's all of them.
func show_verdict(call: Dictionary) -> void:
	show_count(call.found)
	var truth: String
	if call.call == Hand.LIAR:
		truth = "IT WAS A LIE" if call.right else "IT WAS TRUE"
	else:
		truth = "SPOT ON" if call.right else "NOT SPOT ON"
	_verdict.text = "%s. %s." % [truth, _pays(call)]
	_fit(_result)


func _pays(call: Dictionary) -> String:
	if call.losers.size() > 1:
		return "EVERYONE BUT %s PAYS" % _name(call.caller)
	return "%s %s" % [_name(call.losers[0]), "PAY" if call.losers[0] == _seen.me else "PAYS"]


## The host wouldn't have it.
func refuse(why: String) -> void:
	if _seen.my_turn():
		_ask()
		_hint.text = why.to_upper()


## With the ones that count for the bid lit up.
func _show_mine() -> void:
	var face: int = _seen.standing().get("face", 0)
	var all := _mine.get_children()
	for i in mini(all.size(), _seen.mine.size()):
		all[i].value = _seen.mine[i] if _peeking else 0
		all[i].lit = _peeking and face > 0 and _seen.mine[i] in [face, Bids.ONES]


# --- Your move ----------------------------------------------------------------------------------------------------

func _ask() -> void:
	_asking = _seen.my_turn()
	_move.visible = _asking
	_hint.text = KEYS if _asking else WAITING
	_fit(_bottom)
	if not _asking:
		return
	var start := _seen.suggestion()
	_bid.disabled = start.is_empty()
	_liar.disabled = _seen.standing().is_empty()
	_spot_on.disabled = _liar.disabled
	for face in _faces:
		_faces[face].off = _seen.least(face) == 0
	if not start.is_empty():
		_count = start.count
		_face = start.face
	_update()


func _update() -> void:
	_number.text = str(_count)
	for face in _faces:
		_faces[face].lit = face == _face


## Another number; as many as it takes.
func _pick(face: int) -> void:
	if _seen.least(face) == 0:
		return
	_face = face
	_count = maxi(_count, _seen.least(face)) if face != Bids.ONES else _seen.least(face)
	_update()


func _more(by: int) -> void:
	_count = clampi(_count + by, _seen.least(_face), _seen.on_table())
	_update()


func _next(by: int) -> void:
	var at := Bids.FACES.find(_face)
	for i in range(1, Bids.FACES.size()):
		var face: int = Bids.FACES[posmod(at + by * i, Bids.FACES.size())]
		if _seen.least(face) > 0:
			_pick(face)
			return


func _choose_bid() -> void:
	if not _bid.disabled:
		_choose({"move": Hand.BID, "count": _count, "face": _face})


func _choose_liar() -> void:
	if not _liar.disabled:
		_choose({"move": Hand.LIAR})


func _choose_spot_on() -> void:
	if not _spot_on.disabled:
		_choose({"move": Hand.SPOT_ON})


func _choose(move: Dictionary) -> void:
	if not _asking:
		return
	_asking = false
	_move.hide()
	_hint.text = WAITING
	_fit(_bottom)
	chosen.emit(move)


## What to click for this move, in this order (testing).
func buttons_for(move: Dictionary) -> Array:
	if move.move != Hand.BID:
		return [_liar if move.move == Hand.LIAR else _spot_on]
	var out := [_faces[move.face]]
	var count := maxi(_count, _seen.least(move.face)) if move.face != Bids.ONES else _seen.least(move.face)
	for i in absi(move.count - count):
		out.append(_plus if move.count > count else _minus)
	return out + [_bid]


## True if it was for us.
func input(event: InputEvent) -> bool:
	if not _asking or not event.is_pressed() or event.is_echo() or not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	var key: int = event.physical_keycode if event is InputEventKey else KEY_NONE
	if event.is_action("ui_left") or key == KEY_A:
		_next(-1)
	elif event.is_action("ui_right") or key == KEY_D:
		_next(1)
	elif event.is_action("ui_up") or key == KEY_W:
		_more(1)
	elif event.is_action("ui_down") or key == KEY_S:
		_more(-1)
	elif key in [KEY_ENTER, KEY_KP_ENTER] or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		_choose_bid()
	elif key == KEY_L or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y):
		_choose_liar()
	elif key == KEY_O or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		_choose_spot_on()
	else:
		return false
	return true
