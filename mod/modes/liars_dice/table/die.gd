## One bone die. It knows which way up each value is and how to roll; what it shows is up to whoever
## uses it. assets/src/dice_model.py makes the model, around its own middle, with the one on top.
extends Node3D

const EDGE := 0.48
## Where each value is when the die isn't turned. Opposite sides add up to seven.
const FACES := {1: Vector3.UP, 2: Vector3.BACK, 3: Vector3.RIGHT, 4: Vector3.LEFT, 5: Vector3.FORWARD, 6: Vector3.DOWN}

const ROLL := 0.62 # seconds


func build(mesh: Mesh) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	add_child(m)
	hide()


## How to turn it so `value` is up, then `turn` radians around the vertical.
static func way_up(value: int, turn := 0.0) -> Basis:
	var face: Vector3 = FACES[value]
	var up := Basis.IDENTITY
	if face == Vector3.DOWN:
		up = Basis(Vector3.RIGHT, PI)
	elif face != Vector3.UP:
		up = Basis(face.cross(Vector3.UP), PI / 2)
	return Basis(Vector3.UP, turn) * up


## The value that's up when it's turned like this.
static func value_of(turned: Basis) -> int:
	var best := 1
	for value in FACES:
		if (turned * FACES[value]).y > (turned * FACES[best]).y:
			best = value
	return best


## Lies with `value` up. 0 is for a value nobody here knows: there's nothing to see then.
func put(value: int, turn := 0.0) -> void:
	visible = value != 0
	basis = way_up(maxi(value, 1), turn)


## The value that's up, 0 if it isn't there.
func up() -> int:
	return value_of(basis) if visible else 0


## A hop, and it's bigger from then on, until it's put() somewhere again.
func count_it() -> void:
	var rest := basis.orthonormalized()
	var low := position.y
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var size := 1.0 + 0.45 * smoothstep(0.0, 0.5, t)
		basis = rest.scaled(Vector3.ONE * size)
		position.y = low + EDGE / 2 * (size - 1.0) + 0.5 * 4.0 * t * (1.0 - t), 0.0, 1.0, 0.26)


## Thrown from `from` to where `to` is (its middle, so half an edge over the table), with `value` up when it
## stops. The sound is dice_sounds.gd's "roll", which has the same bounces.
func roll(value: int, from: Vector3, to: Vector3, turn := 0.0) -> void:
	put(value, turn)
	var rest := basis
	var along := (to - from) * Vector3(1, 0, 1)
	var over := along.cross(Vector3.DOWN).normalized() if along.length() > 0.01 else Vector3.RIGHT
	var tw := create_tween()
	tw.tween_method(func(t: float):
		position = from.lerp(to, 1.0 - pow(1.0 - t, 1.7))
		position.y = to.y + _hop(t) + (from.y - to.y) * maxf(0.0, 1.0 - t / 0.21)
		basis = Basis(over, -TAU * 1.5 * pow(1.0 - t, 1.6)) * Basis(Vector3.UP, 1.3 * (1.0 - t)) * rest, 0.0, 1.0, ROLL)
	await tw.finished
	position = to
	basis = rest


## How high it bounces, for its way across the table from 0 to 1. On its edges it stands higher than on its side.
static func _hop(t: float) -> float:
	var hops := [[0.21, 0.42, 0.34], [0.42, 0.6, 0.17], [0.6, 0.76, 0.09], [0.76, 0.9, 0.05]]
	for h in hops:
		if t >= h[0] and t < h[1]:
			var x := inverse_lerp(h[0], h[1], t)
			return 4.0 * h[2] * x * (1.0 - x) + 0.08 * (1.0 - t)
	return 0.08 * (1.0 - t)
