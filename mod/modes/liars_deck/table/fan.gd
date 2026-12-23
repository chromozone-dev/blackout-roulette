## What one player has: the cards in their hand, and the ones they've just played, face down in front of it. It knows
## what the cards are if this machine does, but decides nothing: whoever uses it says which go where. A 0 is a card
## nobody here knows: its front is never shown.
##
## The origin is on the table, in the middle of where they play their cards. Its owner sits at +Z. The cards they hold are
## on `palm`, which can be moved anywhere: into a hand, or in front of a camera.
##
## Every move returns when it's done. One at a time.
extends Node3D

const Model = preload("../../../sdk/fx/model.gd")
const Card = preload("card.gd")
const Cards = preload("../rules/cards.gd")
const Sounds = preload("card_sounds.gd")

const MODEL := "assets/cards.glb"

const HELD := Vector3(0, 1.3, 2.1)  # the middle of the fan, unless palm is moved
const LEAN := -0.62                 # its top away from them, or they'd look at its edge
const PIVOT := 3.0                  # the wrist it's spread around, below it
const SPREAD := 0.21                # between two cards
const CHOSEN := 0.42                # how far one is pushed up
const POINTED := 0.13               # and the one that's pointed at
const APART := Card.BEND + Card.THICK * 1.5 # in depth: a corner clears the middle of the card behind it, which stands out
const REST := Vector3(0, 0, 1.75)   # where the hand lies when it isn't held
const ROW := 1.45                   # between two of the cards that are shown, once they've all grown
const INWARDS := 0.25               # a row that points at its owner starts this much further from them, for each in it

## Seconds.
const DEAL := 0.3
const NEXT := 0.085
const LIFT := 0.34
const PLAY := 0.36

var hand: Array[Card] = []
var played: Array[Card] = []        # the last ones, face down until show_played()
var chosen: Array[int] = []         # which of the hand, in the order they were picked
var pointed := -1                   # which of the hand is pointed at
var held := false                   # the fan's up; if not it lies on the table, face down
var palm := Node3D.new()
var sounds := Sounds.new()
var layers := 1                     # what light falls on them, on the table
var held_layers := 1                # and in the hand

var _meshes := {}


func _init() -> void:
	palm.transform = Transform3D(Basis(Vector3.RIGHT, LEAN), HELD)
	add_child(palm)


## False if the model can't be loaded. `folder`: the mod's.
func build(folder: String) -> bool:
	_meshes = Model.load_meshes(folder.path_join(MODEL))
	sounds.setup(folder.path_join("assets"))
	return _meshes.has_all(Cards.NAMES.values())


func new_card(value: int) -> Card:
	var c := Card.new()
	c.build(_meshes, value)
	c.get_child(0).layers = layers
	add_child(c)
	return c


# --- Poses --------------------------------------------------------------------------------------------------

## The `i`th of `count` in the hand, on the palm, the first on the left. Each lies over the one before, so all their
## corners show.
static func in_hand(i: int, count: int, up: bool) -> Transform3D:
	var a := (i - (count - 1) / 2.0) * SPREAD
	var at := Vector3(sin(a) * PIVOT, cos(a) * PIVOT - PIVOT, i * APART)
	if up:
		at += Vector3(sin(a), cos(a), 0) * CHOSEN
	return Transform3D(Basis(Vector3.BACK, -a), at)


## The same hand on the table, face down: the last is at the bottom, so nothing passes through anything as it's turned up.
static func at_rest(i: int, count: int) -> Transform3D:
	var off := i - (count - 1) / 2.0
	return Card.lying(REST + Vector3(off * 0.34, 0, absf(off) * 0.03), false, -off * 0.05, count - 1 - i)


## The `i`th of `count` played, one half over the other, as careless as people are. The same everywhere for the same
## `seed`, which says nothing about what they are.
static func in_front(i: int, count: int, seed: int) -> Transform3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7 + i
	var off := i - (count - 1) / 2.0
	return Card.lying(Vector3(off * 0.5 + rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.1, 0.1)), false, -off * 0.12 + rng.randf_range(-0.12, 0.12), i)


## In a row to be turned over, for whoever sits `turn` around the table from them.
static func shown(i: int, count: int, turn := 0.0) -> Transform3D:
	var middle := Vector3(0, 0, -INWARDS * absf(sin(turn)) * (count - 1) / 2.0)
	return Card.lying(middle + Basis(Vector3.UP, turn) * Vector3((i - (count - 1) / 2.0) * ROW, 0, 0), false, turn, 0)


# --- Moves: each returns when it's done -------------------------------------------------------------------------

## New cards from `from` (in this space), one after the other, face down onto the table. The old ones are gone.
func deal(values: Array, from: Vector3) -> void:
	clear()
	for i in values.size():
		var c := new_card(values[i])
		c.transform = Card.lying(from, false, randf_range(-0.3, 0.3), 3)
		c.flat = true
		hand.append(c)
	for i in range(hand.size() - 1, -1, -1): # the lowest first
		sounds.play(self, "slide", randf_range(-3.0, 0.0))
		_deal_one(hand[i], at_rest(i, hand.size()))
		await _wait(NEXT)
	await _wait(DEAL - NEXT)


func _deal_one(c: Card, to: Transform3D) -> void:
	await c.go(to, DEAL, 0.25, Tween.TRANS_QUAD, Tween.EASE_OUT)
	sounds.play(self, "land", randf_range(-3.0, 0.0))


func clear() -> void:
	for c in hand + played:
		c.queue_free()
	hand.clear()
	played.clear()
	chosen.clear()
	pointed = -1
	held = false


## From the table to the hand or back, where it is.
func _to(parent: Node3D, c: Card) -> void:
	if c.get_parent() != parent:
		c.reparent(parent)
	c.get_child(0).layers = held_layers if parent == palm else layers


## Up into the fan, or down again: all of them together, or they'd pass through each other.
func hold(on: bool) -> void:
	if held == on:
		return
	held = on
	if not on:
		chosen.clear()
		pointed = -1
	sounds.play(self, "take" if on else "lower")
	for i in hand.size():
		_to(palm if on else self, hand[i])
		hand[i].flat = not on
		hand[i].go(_place(i), LIFT, 0.0 if on else 0.15, Tween.TRANS_BACK if on else Tween.TRANS_SINE, Tween.EASE_OUT)
	await _wait(LIFT)


func _place(i: int) -> Transform3D:
	if not held:
		return at_rest(i, hand.size())
	var there := in_hand(i, hand.size(), i in chosen)
	return there.translated_local(Vector3.UP * POINTED) if i == pointed else there


## Only a hint: it comes up a little.
func point_to(i: int) -> void:
	if i == pointed or not held:
		return
	var was := pointed
	pointed = i
	for k in [was, i]:
		if k >= 0 and k < hand.size():
			hand[k].go(_place(k), 0.1, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)


## Which card of the hand is there on the screen, or -1. The last is on top.
func at(camera: Camera3D, point: Vector2) -> int:
	for i in range(hand.size() - 1, -1, -1):
		var corners := PackedVector2Array()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(camera.unproject_position(hand[i].global_transform * Vector3(corner.x * Card.WIDTH / 2, corner.y * Card.HEIGHT / 2, 0)))
		if Geometry2D.is_point_in_polygon(point, corners):
			return i
	return -1


## Picks a card to play, or puts it back. Not more than can be played: false then.
func choose(i: int) -> bool:
	if not held or i < 0 or i >= hand.size():
		return false
	var on := not i in chosen
	if on and chosen.size() >= Cards.MOST:
		return false
	if on:
		chosen.append(i)
	else:
		chosen.erase(i)
	sounds.play(self, "choose" if on else "back")
	hand[i].go(_place(i), 0.12, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	return true


## Nobody called the last ones: they're somebody else's now (the pile's). The lowest first.
func give_up_played() -> Array[Card]:
	var out := played
	played = []
	return out


## And the hand's over for these: the same. The last one's the lowest, as at_rest() has it.
func give_up_hand() -> Array[Card]:
	var out := hand
	out.reverse()
	hand = []
	chosen.clear()
	pointed = -1
	held = false
	return out


## These ones (places in the hand) go face down in front of them, and the rest close up. `seed`: how they come to lie.
## What they played before has to be gone by then.
func play(which: Array, seed: int) -> void:
	for i in which:
		played.append(hand[i])
	hand = hand.filter(func(c): return not c in played)
	chosen.clear()
	pointed = -1
	sounds.play(self, "throw")
	for i in played.size():
		_to(self, played[i])
		played[i].flat = true
		played[i].go(in_front(i, played.size(), seed), PLAY + 0.05 * i, 0.5, Tween.TRANS_QUAD, Tween.EASE_IN)
	await _wait(PLAY * 0.6)
	for i in hand.size():
		hand[i].go(_place(i), 0.25, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await _wait(PLAY * 0.4 - 0.02)
	sounds.play(self, "slap", -2.0 + played.size())
	await _wait(0.05 * played.size() + 0.1)


signal flipped(i: int)

## Someone called: what they played is spread out and turned over, one by one. `flipped` hears about each. `turn`: the right
## way up for whoever sits that far around the table from them.
func show_played(values: Array, turn := 0.0) -> void:
	sounds.play(self, "slide", -3.0, 0.8)
	for i in played.size():
		played[i].go(shown(i, played.size(), turn), 0.22)
	await _wait(0.4)
	for i in played.size():
		sounds.play(self, "flip")
		await played[i].flip(values[i])
		flipped.emit(i)
		await _wait(0.22)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
