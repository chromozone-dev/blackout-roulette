## What the items of Liar's Dice have in common: each is used at somebody's cup on the table, where everyone sees it.
## The stage is that cup's own space (../table/cup.gd): the origin is on the table in the middle of where it stands, its
## owner is at +Z.
##
## result.mine: it's you who's using it. Your camera goes along (look), and what you find out is in the result; the others'
## machines play the same moves and know nothing they could show.
extends "../../../sdk/fx/act.gd"

const Cup = preload("../table/cup.gd")
const Die = preload("../table/die.gd")

## You should be looking from `eye` at `at` now, both in side()'s space.
signal look(eye: Vector3, at: Vector3, fov: float)
## You can go back to where you were.
signal looked
## So many of their hands are on their own cup now (only at their own).
signal grabbed(hands: int)

const FOV := 42.0

var cup: Cup                    # the one it happens at, with the dice this machine knows. Set it before use()
var from := Vector3(0, 0, -7)   # where whoever uses it sits. Set it as well
var layers := 1:                # what light falls on it
	set(v):
		layers = v
		for m in find_children("*", "MeshInstance3D", true, false):
			m.layers = v


func stage() -> String:
	return TABLE


## The hand that does it, too.
func taken_with() -> String:
	return "R"


## Before use(), with the same result: what has to be right before anyone looks.
func prepare(_result: Dictionary) -> void:
	pass


## Afterwards, when the hand's over: takes away what it left on the table.
func tidy() -> void:
	pass


func add(parent: Node3D, name: String) -> MeshInstance3D:
	var m := super(parent, name)
	m.layers = layers
	return m


## The cup as whoever uses it sees it: they're at +Z of this, whoever's cup it is.
func side() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(from.x, from.z)), Vector3.ZERO)


## How far the leather is from the cup's middle, this high up the wall while it stands there.
static func wall(high: float) -> float:
	return lerpf(1.06, 0.9, high / Cup.HEIGHT)


## A pose in side()'s space, for `prop` or anything else on the stage.
func there(at: Vector3, turned := Vector3.ZERO) -> Transform3D:
	return side() * Transform3D(Basis.from_euler(turned), at)


## Moves something to a pose in side()'s space.
func bring(what: Node3D, at: Vector3, turned: Vector3, seconds: float, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT, high := 0.0) -> void:
	var start := what.transform
	var to := there(at, turned)
	# Not tween_property: 4.1 gets a whole transform wrong.
	var tw := create_tween()
	tw.tween_method(func(k: float):
		what.transform = start.interpolate_with(to, k)
		what.position.y += high * 4.0 * k * (1.0 - k), 0.0, 1.0, seconds).set_trans(trans).set_ease(ease)
	await tw.finished
