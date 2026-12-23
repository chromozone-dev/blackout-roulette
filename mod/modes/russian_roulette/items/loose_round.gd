## The Loose Round: a torn box of cartridges with one left in it. That one's knocked out and goes into the cylinder,
## a quick turn so nobody knows where, and it's shut. The gun's worse for everyone after you.
##
## The round is the revolver's own, so it's the same one that slides into the chamber. The box comes from
## assets/src/loose_round_model.py.
extends "../../../sdk/fx/act.gd"

const Revolver = preload("../../../sdk/gun/revolver/revolver.gd")

const I := "res://multiplayer/audio/item audio/"
const M := "res://multiplayer/audio/main audio/"
const PICK_UP := I + "mp_pick up item id 4 cigarettes.ogg" # a small card box too
const PUT_DOWN := I + "mp_place down item id 4 cigarettes.ogg"

const STANDS := Vector3(0.012, 0.115, 0.1675) # the middle hole in front: (0, PITCH / 2) in the model, and it leans
const LEANS := Vector3(-0.05, 0.0, -0.075)
const BIGGER := 1.8                           # than the ones in the gun, to be seen across a table
const MIDDLE := Vector3(0, 0.45, 0)           # of the box

## In the hand it's small, or it wouldn't fit the gun. The round gives up the rest on its way there.
const IN_HAND := 0.72

const BELOW := Vector3(2.5, -2.9, 1.9)        # out of the picture
const SHOWN := Vector3(1.25, -0.35, 1.75)
const TIPPED := PI * 0.5
const HOLD_AT := Vector3(-0.55, 0.3, 0.0)     # the gun makes room. Turned so that you see neither end of the cylinder.
const HOLD_TURN := Vector3(0.3, 0.14, 0.0)

const FURTHEST := 1.75 # how far behind its seat the round is, in the box
const BEHIND := 0.75   # and when the gun takes over (Revolver.insert)

const SPIN := 0.8
## It's shut this long before it stops, so nobody sees it stand still. Less than a chamber's left to turn by then:
## both moves end on the same one.
const CAUGHT := 0.15

var _left := MeshInstance3D.new()  # the round, in the box
var _loose := MeshInstance3D.new() # and out of it


func model() -> String:
	return "loose_round.glb"


func sounds() -> Dictionary:
	return {
		"in": [[0.0, PICK_UP, 0.04, 0.3, 0.92, 9.0]],
		"rattle": [[0.0, PUT_DOWN, 0.31, 0.06, 1.3, 8.0], [0.015, M + "mp_shell drop4.ogg", 0.085, 0.05, 1.3, 4.0],
			[0.09, M + "mp_shell drop3.ogg", 0.235, 0.04, 1.45, 0.0], [0.15, M + "mp_shell drop4.ogg", 0.185, 0.04, 1.4, -3.0]],
		"tip": [[0.0, PICK_UP, 0.09, 0.2, 1.15, 5.0]],
		"knock": [[0.0, PUT_DOWN, 0.31, 0.09, 0.95, 16.0], [0.0, PUT_DOWN, 0.015, 0.1, 1.0, 4.0], [0.02, M + "mp_shell drop3.ogg", 0.235, 0.05, 1.3, 2.0]],
		"slide": [[0.0, PUT_DOWN, 0.015, 0.16, 1.25, 6.0], [0.09, M + "mp_shell drop5.ogg", 0.475, 0.07, 1.35, -5.0]],
		"gone": [[0.0, PICK_UP, 0.09, 0.22, 0.8, 5.0], [0.42, PUT_DOWN, 0.0, 0.0, 0.95, 0.0]], # it lands somewhere
	}


func seconds() -> float:
	return 3.0


func build(folder: String) -> bool:
	var rounds := Model.load_parts(folder.path_join(Revolver.MODEL))
	if not rounds.has("round"):
		return false
	_left.mesh = rounds["round"][0]
	_loose.mesh = _left.mesh
	if not super(folder):
		return false
	add_child(_loose)
	_loose.hide()
	return true


func assemble() -> void:
	var box := add(prop, "box")
	box.scale = Vector3.ONE * IN_HAND
	box.position = -MIDDLE * IN_HAND
	prop.add_child(_left)
	_left.transform = _in_box()


func standing() -> Node3D:
	var root := super()
	var one := MeshInstance3D.new()
	one.name = "round"
	one.mesh = _left.mesh
	root.add_child(one)
	one.transform = _upright()
	return root


## Tip up (the gun has them along -Z), in the box's own space.
func _upright() -> Transform3D:
	return Transform3D((Basis.from_euler(LEANS) * Basis(Vector3.RIGHT, PI / 2)).scaled(Vector3.ONE * BIGGER), STANDS)


## The same in `prop`.
func _in_box() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * IN_HAND), -MIDDLE * IN_HAND) * _upright()


func use(_result: Dictionary) -> void:
	_left.transform = _in_box()
	_left.show()
	prop.position = BELOW
	prop.rotation = Vector3(0.1, -0.5, -0.5)
	prop.show()
	sound("in")
	move(hold, HOLD_AT, HOLD_TURN, 0.45)
	gun.swing_out()
	await move(prop, SHOWN, Vector3(0.42, -0.3, 0.05), 0.42, Tween.TRANS_QUAD, Tween.EASE_OUT)
	sound("rattle")
	await _rattle()
	await wait(0.14)

	# Over on its side behind the cylinder, its mouth to the chamber it's for: not the next one.
	var chamber: int = gun.on_top(1)
	var before: int = gun.chambers[chamber]
	var seat: Transform3D = global_transform.affine_inverse() * gun.seat_of(chamber)
	var turned := Basis.from_euler(HOLD_TURN) * Basis(Vector3.BACK, TIPPED)
	var at := seat.origin + seat.basis.z * FURTHEST - turned * _left.position
	sound("tip")
	await move(prop, at, turned.get_euler(), 0.3)
	await _knock(at, seat.basis.z, 0.16)
	await _knock(at, seat.basis.z, 0.3)
	await _slide_out(seat)
	sound("gone")
	_leave()
	await wait(0.12) # a moment to see what's going in
	_loose.hide()
	await gun.insert(chamber)
	gun.spin(randi_range(14, 19), SPIN)
	await wait(SPIN - CAUGHT)
	move(hold, Vector3.ZERO, Vector3.ZERO, 0.24)
	await gun.swing_in()
	gun.put(chamber, before) # what's in there is nobody's business
	await wait(0.16)


## It stands loose in its hole.
func _rattle() -> void:
	var home := _left.rotation
	var tw := create_tween()
	for lean in [0.10, -0.07, 0.04]:
		tw.tween_property(_left, "rotation", home + Vector3(0, 0, lean), 0.045)
	tw.tween_property(_left, "rotation", home, 0.04)
	await tw.finished


## A jerk towards the gun: the box stops, the round doesn't. `out`: how far it comes.
func _knock(at: Vector3, back: Vector3, out: float) -> void:
	var tw := create_tween()
	tw.tween_property(prop, "position", at + back * 0.13, 0.07).set_trans(Tween.TRANS_SINE)
	tw.tween_property(prop, "position", at, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	sound("knock")
	create_tween().tween_property(_left, "position:y", _left.position.y + out, 0.07).set_ease(Tween.EASE_OUT)
	await wait(0.07)


## The rest of the way on its own, until the gun has it.
func _slide_out(seat: Transform3D) -> void:
	sound("slide")
	_loose.transform = prop.transform * _left.transform
	_left.hide()
	_loose.show()
	var from := _loose.transform
	var to := Transform3D(seat.basis, seat.origin + seat.basis.z * BEHIND)
	# Not tween_property: 4.1 gets a whole transform wrong.
	var tw := create_tween()
	tw.tween_method(func(k: float): _loose.transform = from.interpolate_with(to, k), 0.0, 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished


func _leave() -> void:
	await move(prop, BELOW, prop.rotation + Vector3(0.3, 0.2, -0.9), 0.34, Tween.TRANS_QUAD, Tween.EASE_IN)
	prop.hide()


func moments() -> Array:
	return [0.6, 1.5, 1.86]
