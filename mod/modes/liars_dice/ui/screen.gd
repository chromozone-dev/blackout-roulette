## The screen in a hand: the bid that stands in the corner, and your move when it's your turn. Your dice are where they
## are: under your cup, and your items on the table. It shows what item_seen.gd knows and says what you picked; whether
## that's allowed is up to the host.
##
## With the mouse, the keys (arrows or WASD, Enter to bid, L for liar, O for spot on, 1 and 2 for your items) or a controller
## (its pad, A, Y, RB, and LB for the items).
extends "../../../sdk/gun/hand_screen.gd"

const Seen = preload("../rules/item_seen.gd")
const ItemRound = preload("../rules/item_round.gd")
const Items = preload("../items/catalog.gd")
const Hand = preload("../rules/hand.gd")
const Bids = preload("../rules/bids.gd")
const DieFace = preload("die_face.gd")
const ThingButton = preload("thing_button.gd")

const WAITING := "HOLD E: PEEK"
const SIZE_BID := 34
const HINT_AT := -110.0
const HINT_TO := -64.0   # clear of the brackets around what's under it
const GOLD := Color(0.95, 0.66, 0.14)

var place_of := func(_key: String) -> Rect2: return Rect2() # where that item of yours is on the screen
var order := func(sockets: Array) -> Array: return sockets  # who's on your left first

var _seen := Seen.new()
var _count := 1
var _face := 2

var _top: Control          # the bid that stands
var _who: Label
var _amount: Label
var _of: DieFace
var _result: PanelContainer # the call, in the middle of the ring: no dice there
var _verdict: Label
var _claim: Label
var _claim_of: DieFace
var _found: Label
var _move: HBoxContainer
var _number: Label
var _faces := {}  # face -> DieFace
var _minus: Choice
var _plus: Choice
var _bid: Choice
var _liar: Choice
var _spot_on: Choice
var _hint: Label
var _peek: Label
var _saw: VBoxContainer    # what you saw through a peephole
var _things := {}          # key -> ThingButton: what you can use now
var _item := ""            # the one you've picked
var _target := -1          # and whose cup it's for
var _uses: HBoxContainer   # who that can be, and to do it
var _use: Choice
var _back: Choice
var _news: HBoxContainer   # what somebody does with theirs
var _said: Label
var _said_of: DieFace


func _init() -> void:
	super()
	_top = VBoxContainer.new()
	_top.position = Vector2(MARGIN + 4, 6)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override("separation", -2)
	var row := _row(_top, 8)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_amount = _plain("", SIZE_BID, Color.WHITE)
	row.add_child(_amount)
	_of = DieFace.new(30)
	row.add_child(_of)
	_who = _plain("", Hud.SIZE_DETAIL, Hud.TEXT)
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_top.add_child(_who)
	_saw = VBoxContainer.new()
	_saw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_saw.add_theme_constant_override("separation", 3)
	_top.add_child(_saw)
	add_child(_top)
	_build_move()
	_uses = _moves()
	_use = Choice.new("USE IT", "ENTER", _choose_item, GOLD)
	_back = Choice.new("BACK", "", _put_back)
	_news = _moves()
	_news.add_theme_constant_override("separation", 8)
	_said = _plain("", Hud.SIZE_LINE, Color.WHITE)
	_news.add_child(_said)
	_said_of = DieFace.new(24)
	_news.add_child(_said_of)
	_hint = _across(Hud.SIZE_DETAIL, Hud.TEXT, HINT_AT)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.offset_bottom = HINT_TO
	_peek = _across(Hud.SIZE_NOTE, Hud.DIM, -28)
	_peek.text = WAITING
	_peek.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_peek.offset_right = -MARGIN

	_result = _strip(0.43)
	var said: Control = _result.get_child(0)
	row = _row(said, 8)
	_claim = _plain("", SIZE_BID, Color.WHITE)
	row.add_child(_claim)
	_claim_of = DieFace.new(30)
	row.add_child(_claim_of)
	_found = _plain("", Hud.SIZE_TITLE, Hud.YOU)
	said.add_child(_found)
	_verdict = _plain("", Hud.SIZE_LINE, Color.WHITE)
	said.add_child(_verdict)
	add_child(_result)


func _exit_tree() -> void:
	for b in [_use, _back]:
		if b.get_parent() == null:
			b.free()


func _build_move() -> void:
	_move = _moves()
	_move.add_theme_constant_override("separation", 5)
	_minus = Choice.new("-", "", _more.bind(-1))
	_move.add_child(_minus)
	_number = _plain("", 24, Color.WHITE)
	_number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.custom_minimum_size = Vector2(46, Choice.HIGH - 18)
	_move.add_child(_number)
	_plus = Choice.new("+", "", _more.bind(1))
	_move.add_child(_plus)
	_move.add_child(_gap(4))
	for face in Bids.FACES:
		var d := DieFace.new(27, face)
		d.pickable = true
		d.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		d.pressed.connect(_pick.bind(face))
		_faces[face] = d
		_move.add_child(d)
	_move.add_child(_gap(16))
	_bid = Choice.new("BID", "ENTER", _choose_bid)
	_move.add_child(_bid)
	_move.add_child(_gap(10))
	_liar = Choice.new("LIAR", "L", _choose_liar, LIAR)
	_move.add_child(_liar)
	_move.add_child(_gap(10))
	_spot_on = Choice.new("SPOT ON", "O", _choose_spot_on, GOLD)
	_move.add_child(_spot_on)


# --- What it shows ---------------------------------------------------------------------------------------------

func hide_all() -> void:
	super()
	for c in [_top, _move, _hint, _peek, _result, _uses, _news]:
		c.hide()
	_clear_things()


## Everyone's shaking: nothing to see yet.
func shaking(seen: Seen) -> void:
	hide_all()
	_seen = seen


func _name(socket: int) -> String:
	return _name_unless_you(socket, _seen.me)


## The bid that stands. Whose turn it is you see: you're looking at them.
func show_turn(seen: Seen) -> void:
	_seen = seen
	var bid := seen.standing()
	_top.visible = seen.turn >= 0
	_amount.get_parent().visible = not bid.is_empty()
	if not bid.is_empty():
		_amount.text = "%dx" % bid.count
		_of.value = bid.face
	_who.text = "  ·  ".join(([_name(bid.player)] if not bid.is_empty() else []) + ["%d DICE" % seen.on_table()])
	_peek.visible = not seen.mine.is_empty()
	_news.hide()
	_show_saw()
	_ask()


func _show_saw() -> void:
	for c in _saw.get_children():
		c.queue_free()
	for it in _seen.saw:
		var row := _row(_saw, 6)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_child(DieFace.new(20, it.value))
		row.add_child(_plain("UNDER %s'S CUP" % _name(it.player), Hud.SIZE_DETAIL, Hud.YOU))


## Someone uses an item, for as long as that takes.
func show_item(event: Dictionary) -> void:
	_asking = false
	for c in [_move, _hint, _peek, _uses]:
		c.hide()
	_clear_things()
	var name: String = Items.spec(event.item).name
	var mine: bool = event.player == _seen.me
	_said.text = "%s %s THE %s%s" % [_name(event.player), "USE" if mine else "USES", name,
		(" ON YOUR CUP" if event.target == _seen.me else " ON %s'S CUP" % _name(event.target)) if Items.needs_target(event.item) else ""]
	_said_of.hide()
	_news.visible = not mine # you know


## It was yours, and this was the die.
func show_lost(value: int) -> void:
	_said.text = "THEY CRUSHED YOUR"
	_said_of.value = value
	_said_of.show()
	_news.show()


## Someone's had enough.
func show_call(call: Dictionary) -> void:
	_asking = false
	for c in [_top, _move, _hint, _peek, _uses, _news]:
		c.hide()
	_clear_things()
	var liar: bool = call.call == Hand.LIAR
	_verdict.text = "%s %s %s." % [_name(call.caller), "CALL" if call.caller == _seen.me else "CALLS", "%s A LIAR" % _name(call.bidder) if liar else "IT SPOT ON"]
	_claim.text = "%dx" % call.count
	_claim_of.value = call.face
	show_count(0)
	_result.show()


## The cups come up: so many of the bid so far.
func show_count(found: int) -> void:
	_found.text = "THERE %s %d" % ["IS" if found == 1 else "ARE", found]


## And that's all of them.
func show_verdict(call: Dictionary) -> void:
	show_count(call.found)
	var truth: String
	if call.call == Hand.LIAR:
		truth = "IT WAS A LIE" if call.right else "IT WAS TRUE"
	else:
		truth = "SPOT ON" if call.right else "NOT SPOT ON"
	_verdict.text = "%s. %s." % [truth, _pays(call)]


func _pays(call: Dictionary) -> String:
	if call.losers.size() > 1:
		return "EVERYONE BUT %s PAYS" % _name(call.caller)
	return "%s %s" % [_name(call.losers[0]), "PAY" if call.losers[0] == _seen.me else "PAYS"]


## The host wouldn't have it.
func refuse(why: String) -> void:
	if _seen.my_turn():
		_ask()
		_hint.text = why.to_upper()


# --- Your move ----------------------------------------------------------------------------------------------------

func _ask() -> void:
	_asking = _seen.my_turn()
	_move.visible = _asking
	_hint.text = ""
	_hint.visible = _asking
	_uses.hide()
	_clear_things()
	if not _asking:
		return
	_offer_things()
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
	_number.text = "%dx" % _count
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
	for c in [_move, _hint, _uses]:
		c.hide()
	_clear_things()
	chosen.emit(move)


# --- Your items ----------------------------------------------------------------------------------------------------

func _clear_things() -> void:
	for b in _things.values():
		b.queue_free()
	_things.clear()
	_item = ""


## One a turn.
func _offer_things() -> void:
	for key in _seen.my_items() if not _seen.used else []:
		var b := ThingButton.new(Items.spec(key).name, str(_things.size() + 1), _pick_thing.bind(key))
		add_child(b)
		_things[key] = b
	_follow_things()


## They're where the items are, whatever your camera does.
func _process(_delta: float) -> void:
	if _asking:
		_follow_things()


func _follow_things() -> void:
	for key in _things:
		_things[key].put_over(place_of.call(key))


## What it does, and whose cup. The same key again puts it back.
func _pick_thing(key: String) -> void:
	if not _asking or not _things.has(key):
		return
	if _item == key:
		_put_back()
		return
	_item = key
	for k in _things:
		_things[k].picked = k == key
	_move.hide()
	_offer_cups()
	_uses.show()


func _put_back() -> void:
	_item = ""
	for b in _things.values():
		b.picked = false
	_uses.hide()
	_hint.text = ""
	_move.visible = _asking


func _offer_cups() -> void:
	for c in _uses.get_children():
		_uses.remove_child(c)
		if not c in [_use, _back]:
			c.queue_free()
	_hint.text = Items.spec(_item).description
	_target = -1
	_use.disabled = false
	if Items.needs_target(_item):
		var others: Array = _others()
		var open := _seen.open_to(_item, others)
		for s in others:
			var b := Choice.new(_name(s), "", _aim.bind(s))
			b.set_meta("socket", s)
			b.disabled = not s in open
			_uses.add_child(b)
		_use.disabled = open.is_empty()
		if open.is_empty():
			_hint.text = Items.refusal(_item, _seen.me, others[0], _seen.dice, _seen.standing()).to_upper()
		else:
			_aim(open[(open.size() - 1) / 2]) # who's across
	_uses.add_child(_use)
	_back.key = str(_things.keys().find(_item) + 1)
	_uses.add_child(_back)


## Everyone else who has a cup.
func _others() -> Array:
	return order.call(_seen.dice.keys().filter(func(s): return s != _seen.me))


func _aim(socket: int) -> void:
	_target = socket
	for b in _uses.get_children():
		if b.has_meta("socket"):
			b.picked = b.get_meta("socket") == socket


func _next_cup(by: int) -> void:
	var open := _seen.open_to(_item, _others()) if Items.needs_target(_item) else []
	if not open.is_empty():
		_aim(open[clampi(open.find(_target) + by, 0, open.size() - 1)])


func _choose_item() -> void:
	if _item != "" and not _use.disabled:
		_choose({"move": ItemRound.ITEM, "item": _item, "target": _target})


## What to click for this move, in this order (testing).
func buttons_for(move: Dictionary) -> Array:
	if move.move == ItemRound.ITEM: # one after the other: picking it brings the rest up
		if _item != move.item:
			return [_things[move.item]] if _things.has(move.item) else []
		return _uses.get_children().filter(func(b): return b.get_meta("socket", -1) == move.target and b.has_meta("socket")) + [_use]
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
	var button: int = event.button_index if event is InputEventJoypadButton else JOY_BUTTON_INVALID
	if key in [KEY_1, KEY_2] or button == JOY_BUTTON_LEFT_SHOULDER:
		return _thing_key(key)
	if _item != "":
		return _item_input(event, key, button)
	if event.is_action("ui_left") or key == KEY_A:
		_next(-1)
	elif event.is_action("ui_right") or key == KEY_D:
		_next(1)
	elif event.is_action("ui_up") or key == KEY_W:
		_more(1)
	elif event.is_action("ui_down") or key == KEY_S:
		_more(-1)
	elif key in [KEY_ENTER, KEY_KP_ENTER] or button == JOY_BUTTON_A:
		_choose_bid()
	elif key == KEY_L or button == JOY_BUTTON_Y:
		_choose_liar()
	elif key == KEY_O or button == JOY_BUTTON_RIGHT_SHOULDER:
		_choose_spot_on()
	else:
		return false
	return true


## 1 or 2, or a controller's shoulder button: that goes through them, and back to your bid.
func _thing_key(key: int) -> bool:
	var mine := _things.keys()
	if mine.is_empty():
		return false
	if key != KEY_NONE:
		if key - KEY_1 >= mine.size():
			return false
		_pick_thing(mine[key - KEY_1])
	elif _item == mine[-1]:
		_put_back()
	else:
		_pick_thing(mine[mine.find(_item) + 1])
	return true


## With an item picked, everything's about that.
func _item_input(event: InputEvent, key: int, button: int) -> bool:
	if event.is_action("ui_left") or key == KEY_A:
		_next_cup(-1)
	elif event.is_action("ui_right") or key == KEY_D:
		_next_cup(1)
	elif key in [KEY_ENTER, KEY_KP_ENTER] or button == JOY_BUTTON_A:
		_choose_item()
	elif key == KEY_BACKSPACE or button == JOY_BUTTON_B:
		_put_back()
	else:
		return false
	return true
