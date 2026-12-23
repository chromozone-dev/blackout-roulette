## One card, around its own middle: its front faces +Z, its top is +Y. What it shows is up to whoever uses it; a card
## nobody here knows has a blank front, and is never turned over before it's told what it is.
## assets/src/cards_model.py makes the model; the sizes here are the same.
extends Node3D

const Cards = preload("../rules/cards.gd")

const WIDTH := 1.15
const HEIGHT := 1.61
const THICK := 0.012
const BEND := 0.035 # its middle stands out towards whoever holds it
const GROWN := 1.22 # pointed out
const FLAT := 0.35  # how much of that's left on the table, or its edges would come up through the card on top

var value := Cards.UNKNOWN
var flat := false: # from the next move on; at once if it isn't in the tree
	set(v):
		flat = v
		if not is_inside_tree():
			_mesh.scale.z = _bent()
var _mesh := MeshInstance3D.new()
var _meshes := {}
var _move: Tween


## `meshes`: the model's, by name.
func build(meshes: Dictionary, what := Cards.UNKNOWN) -> void:
	_meshes = meshes
	add_child(_mesh)
	show_value(what)


func show_value(what: int) -> void:
	value = what
	_mesh.mesh = _meshes[Cards.NAMES[what]]


## Lying on the table, `turn` radians around the vertical, `on` cards deep in a pile. Face up it's the right way up for
## whoever sits at +Z. Face down its top is towards them, so it only has to be tipped up to be read: turned any other
## way it's half a turn, and one card would go round by the left and the next by the right.
static func lying(at: Vector3, face_up: bool, turn := 0.0, on := 0, bend := BEND * FLAT) -> Transform3D:
	var turned := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -PI / 2 if face_up else PI / 2)
	# It rests on its edges, or on its middle.
	return Transform3D(turned, at + Vector3(0, THICK / 2 + on * THICK * 1.6 + (0.0 if face_up else bend), 0))


func _bent() -> float:
	return FLAT if flat else 1.0


## Goes there, `high` over the straight way. One move at a time: a new one starts from wherever it is. `turns`: whole
## turns around its own long side on the way, for a flourish.
func go(to: Transform3D, seconds: float, high := 0.0, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT, turns := 0) -> void:
	stop()
	var from := transform
	var bent := _mesh.scale.z
	_move = create_tween()
	_move.tween_method(func(t: float):
		transform = from.interpolate_with(to, t)
		_mesh.scale.z = lerpf(bent, _bent(), clampf(t, 0.0, 1.0))
		if turns != 0:
			basis = basis * Basis(Vector3.UP, TAU * turns * t)
		position.y += high * 4.0 * t * (1.0 - t), 0.0, 1.0, seconds).set_trans(trans).set_ease(ease)
	await get_tree().create_timer(seconds, false).timeout # not the tween: it never finishes if it's cut short


func stop() -> void:
	if _move != null:
		_move.kill()


## Over it goes where it lies, end over end: whoever sits at +Z sees it first. `what` it turns out to be.
func flip(what: int, seconds := 0.34) -> void:
	stop()
	show_value(what)
	var from := transform
	var up := position.y - BEND * _bent()
	_move = create_tween()
	_move.tween_method(func(t: float):
		basis = from.basis * Basis(Vector3.RIGHT, -PI * t)
		position.y = lerpf(from.origin.y, up, t) + sin(PI * t) * (HEIGHT / 2 + 0.1), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(seconds, false).timeout


## This one gave them away, or didn't: a hop, and it's bigger from then on.
func point_out() -> void:
	stop()
	var from := transform
	_move = create_tween()
	_move.tween_method(func(t: float):
		transform = Transform3D(from.basis.scaled(Vector3.ONE * lerpf(1.0, GROWN, smoothstep(0.0, 0.5, t))), from.origin + Vector3(0, 0.02 + 0.35 * 4.0 * t * (1.0 - t), 0)), 0.0, 1.0, 0.26)
