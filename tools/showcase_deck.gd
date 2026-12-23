## Liar's Deck in the showcase: the deck, and somebody's hand of five to look at, play from and turn over
## (modes/liars_deck/table).
extends "showcase_exhibit.gd"

const Fan = preload("res://mod/modes/liars_deck/table/fan.gd")
const Card = preload("res://mod/modes/liars_deck/table/card.gd")
const Cards = preload("res://mod/modes/liars_deck/rules/cards.gd")
const Deck = preload("res://mod/modes/liars_deck/table/deck.gd")

const DECK_AT := Vector3(-3.0, 0, -0.5)

var fan: Fan
var rank := Cards.KING
var _deck := Deck.new()
var _left: Array[int] = []
var _shown := false # somebody called


func build(folder: String) -> bool:
	fan = Fan.new()
	add_child(fan)
	if not fan.build(folder):
		return false
	add_child(_deck)
	_deck.position = DECK_AT
	_deck.build(fan)
	for v in [Cards.KING, Cards.ACE, Cards.JOKER, Cards.QUEEN, Cards.KING]:
		var c := fan.new_card(v)
		c.reparent(fan.palm)
		fan.hand.append(c)
	fan.held = true
	_settle()
	_thin()
	return true


## The cards in the hand aren't in the deck.
func _thin() -> void:
	_deck.leave(Cards.deck().size() - fan.hand.size() - fan.played.size())


func _settle() -> void:
	for i in fan.hand.size():
		fan.hand[i].stop()
		fan.hand[i].transform = fan._place(i)


func title() -> String:
	return "LIAR'S DECK"


func hint() -> String:
	return "1-5 PICK UP TO THREE   ENTER PLAY THEM   L LIAR!   E DOWN / UP   SPACE NEW HAND"


func distance() -> float:
	return 8.5


func place() -> Vector3:
	return Vector3(5.6, 0, 0.6)


func stage() -> Vector3:
	return Vector3.ZERO


func middle() -> Vector3:
	return Vector3(-0.3, 0.8, 0.9)


func facing() -> float:
	return 0.0


## You'd be choosing from the backs of your cards.
func turns() -> bool:
	return false


func takes(key: Key) -> bool:
	return key >= KEY_1 and key <= KEY_5


func picked() -> void:
	fan.sounds.play(self, "take")


func status() -> String:
	if _shown:
		var right := fan.played.all(func(c): return Cards.counts(c.value, rank))
		return "ALL %s. WHOEVER CALLED PULLS THE TRIGGER." % Cards.title(rank, 2) if right else "A LIAR. THEY PULL THE TRIGGER."
	if not fan.played.is_empty():
		return "\"%d %s\"" % [fan.played.size(), Cards.title(rank, fan.played.size())]
	return "%s'S TABLE. JOKERS ARE WILD." % Cards.title(rank)


func press(key: Key) -> void:
	match key:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			fan.choose(key - KEY_1)
		KEY_ENTER, KEY_KP_ENTER:
			if not fan.chosen.is_empty():
				_shown = false
				_do(fan.play.bind(fan.chosen.duplicate(), randi()))
		KEY_L:
			if not fan.played.is_empty() and not _shown:
				_do(call_it)
		KEY_E:
			_do(fan.hold.bind(not fan.held))
		KEY_SPACE:
			_do(new_hand)


## One thing at a time.
func _do(what: Callable) -> void:
	busy = true
	await what.call()
	busy = false
	changed.emit()


func call_it() -> void:
	_deck.take(fan.give_up_hand()) # to see the table
	await fan.show_played(fan.played.map(func(c): return c.value))
	_shown = true
	for c in fan.played:
		if not Cards.counts(c.value, rank):
			c.point_out()


func new_hand(values: Array = []) -> void:
	_shown = false
	fan.clear()
	rank = Cards.RANKS.pick_random()
	changed.emit()
	_thin()
	await _deck.shuffle()
	if values.is_empty():
		values = Cards.deck()
		values.shuffle()
		values = values.slice(0, Cards.EACH)
	_deck.deal(Cards.EACH, Fan.NEXT)
	await fan.deal(values, DECK_AT + Vector3(0, 0.3, 0))
	await fan.hold(true)


# --- Stills -------------------------------------------------------------------------------------------------------

## The camera, there at once.
func _look(app, from_angle: float, pitch: float, dist: float, at: Vector3) -> void:
	rotation.y = from_angle
	app.pitch = pitch
	app.dist = dist
	app.focus = at
	app._cam_dist = dist
	app._cam_focus = at
	await app.wait(0.1)


## Keys, the way they come in from the window.
func _type(app, typed: Array) -> void:
	for key in typed:
		var e := InputEventKey.new()
		e.keycode = key
		e.pressed = true
		app._input_event(e)


func stills(app) -> void:
	seed(5)
	await _look(app, 0.0, 0.5, 8.0, Vector3(-0.3, 0.8, 0.9))
	await app.save_still("liars_deck")
	await _look(app, 0.0, 0.62, 4.4, Fan.HELD)
	await app.save_still("liars_deck_hand")
	await _look(app, PI, 0.35, 6.5, Vector3(0, 0.9, 0.9))
	await app.save_still("liars_deck_from_across")
	await _look(app, 0.0, 0.55, 6.0, Vector3(0, 0.6, 1.0))
	_type(app, [KEY_2, KEY_3, KEY_5, KEY_1]) # the last one's too many
	await app.wait(0.3)
	await app.save_still("liars_deck_choosing")
	_type(app, [KEY_ENTER])
	await app.wait(0.24)
	await app.save_still("liars_deck_playing")
	await app.wait(0.6)
	await app.save_still("liars_deck_played")
	_type(app, [KEY_E])
	await app.wait(0.5)
	await app.save_still("liars_deck_lowered")
	_type(app, [KEY_L])
	await app.wait(0.62)
	await app.save_still("liars_deck_flipping")
	await app.wait(2.2)
	await app.save_still("liars_deck_shown")
	await _look(app, 0.0, 1.0, 10.0, Vector3(0, 0, 0.6))
	await app.save_still("liars_deck_shown_10_units")
	await _look(app, 0.0, 0.55, 7.0, Vector3(-1.2, 0.5, 0.6))
	busy = true
	new_hand([Cards.ACE, Cards.ACE, Cards.QUEEN, Cards.KING, Cards.JOKER])
	await app.wait(0.5)
	await app.save_still("liars_deck_riffle")
	await app.wait(0.95)
	await app.save_still("liars_deck_dealing")
	await app.wait(0.5)
	await app.save_still("liars_deck_lifting")
	await app.wait(1.0)
	await app.save_still("liars_deck_dealt")
	await _faces(app)


func _faces(app) -> void:
	fan.hide()
	var row := []
	var lean := Basis(Vector3.RIGHT, -0.5)
	for i in 8: # the last two are the back and a blank front
		var c := Card.new()
		add_child(c)
		c.build(fan._meshes, [Cards.ACE, Cards.KING, Cards.QUEEN, Cards.JOKER, Cards.CHAOS, Cards.MASTER, Cards.UNKNOWN, Cards.UNKNOWN][i])
		c.transform = Transform3D(lean * Basis(Vector3.UP, PI if i == 6 else 0.0), Vector3((i % 4 - 1.5) * 1.3, 0.9, 0) + lean.y * (0.0 if i > 3 else 1.75))
		row.append(c)
	await _look(app, 0.0, 0.5, 6.0, Vector3(0, 0.9, 0) + lean.y * 1.08)
	await app.save_still("liars_deck_faces")
	for c in row:
		c.queue_free()
	fan.show()
