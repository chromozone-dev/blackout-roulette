## The deck, face down in the middle: it's shuffled, and gets thinner as it's dealt. What's out of play goes on top of what's
## left of it. Which card is where means nothing here, the host has long decided that.
extends Node3D

const Card = preload("card.gd")
const Cards = preload("../rules/cards.gd")
const Fan = preload("fan.gd")

const CUT := 0.2      # seconds
const RIFFLE := 0.62
const SQUARE := 0.16
const ASIDE := 0.72   # how far apart the halves are
const TOSS := 0.4
const LOOSE := Card.THICK + Card.BEND * Card.FLAT # from one to the next, however they're turned

var _cards: Array[Card] = []
var _tossed: Array[Card] = []
var _layers := 1
var _sounds


## With any fan's cards and sounds.
func build(fan: Fan) -> void:
	_sounds = fan.sounds
	_layers = fan.layers
	for i in Cards.deck().size():
		var c := Card.new()
		c.build(fan._meshes)
		c.get_child(0).layers = fan.layers
		c.transform = _place(i)
		add_child(c)
		_cards.append(c)


static func seconds() -> float:
	return CUT + 0.04 + RIFFLE + 0.12 + SQUARE


static func _place(i: int, side := 0.0) -> Transform3D:
	return Card.lying(Vector3(side, 0, 0.008 * sin(i * 2.1)), false, 0.35 + 0.02 * sin(i * 3.7), i, Card.BEND)


## The `i`th on the pile, on the `left` cards of the deck: as careless as people are.
static func tossed(i: int, left: int) -> Transform3D:
	var high := (left * Card.THICK * 1.6 + Card.BEND if left > 0 else 0.0) + i * LOOSE
	return Card.lying(Vector3(0.36 * sin(i * 2.4), high, 0.36 * sin(i * 1.7 + 1.0)), false, 0.35 + 1.3 * sin(i * 4.1))


## These are out of play, the first is the lowest. From now on they're its own.
func take(cards: Array[Card]) -> void:
	if cards.is_empty():
		return
	_sounds.play(self, "slide", -3.0, 0.9)
	var left := _cards.filter(func(c): return c.visible).size()
	for c in cards:
		c.reparent(self)
		c.get_child(0).layers = _layers
		c.flat = true
		c.go(tossed(_tossed.size(), left), TOSS, 0.5, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)
		_tossed.append(c)


## So many are still there, and nothing's out of play.
func leave(count: int) -> void:
	for c in _tossed:
		c.queue_free()
	_tossed.clear()
	for i in _cards.size():
		_cards[i].visible = i < count


## So many go from the top at once.
func deal_one_each(players: int) -> void:
	var there := _cards.filter(func(c): return c.visible)
	for c in there.slice(maxi(there.size() - players, 0)):
		c.hide()


## This many go from the top, one every so often.
func deal(count: int, every: float) -> void:
	for i in count:
		_cards[_cards.size() - 1 - i].hide()
		await _wait(every)


## Cut in two, and let go into each other.
func shuffle() -> void:
	leave(_cards.size())
	var half := _cards.size() / 2
	_sounds.play(self, "slide", -2.0, 0.8)
	for i in _cards.size():
		_cards[i].go(_place(i % half, ASIDE if i >= half else -ASIDE), CUT, 0.2)
	await _wait(CUT + 0.04)
	_sounds.riffle(self, _cards.size(), RIFFLE)
	for i in _cards.size():
		_fall(_cards[i], (i % half) * 2 + int(i >= half)) # which one falls next
	await _wait(RIFFLE + 0.12)
	_cards.sort_custom(func(a, b): return a.position.y < b.position.y)
	_sounds.play(self, "square")
	await _wait(SQUARE)


func _fall(c: Card, place: int) -> void:
	await _wait(RIFFLE * place / _cards.size())
	c.go(_place(place), 0.1, 0.12)


func _wait(seconds_: float) -> void:
	await get_tree().create_timer(seconds_, false).timeout
