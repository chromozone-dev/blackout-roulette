## Gun Oil: an old pump can. The cylinder comes out, the spout goes to it, two pumps with the thumb, and it
## gets a harder spin than it ever had. assets/src/gun_oil_model.py makes the model; the sizes here are the same.
extends "../../../sdk/fx/act.gd"

const Revolver = preload("../../../sdk/gun/revolver/revolver.gd")

const A := "res://audio/"

const MIDDLE := Vector3(0.05, 0.5, 0.0)     # of the tin, where a hand goes round it
const TIP := Vector3(-0.6, 1.827, 0.0)      # the end of the spout
const RIM := 0.028                          # it leans, so its rim comes this much lower than its middle
const PRESSED := deg_to_rad(-27)            # the thumb plate, all the way down

## The open cylinder's axis runs along X here. OILED is a spot on its smooth part, behind the flutes: how far along it,
## and how far around from its top, towards you.
const CYLINDER_R := 0.37
const OILED_X := 0.165
const OILED_ANGLE := deg_to_rad(35)
const RUN_ANGLE := deg_to_rad(92)           # how far the oil runs before the spin throws it off

const AWAY := Vector3(2.7, -3.1, 1.5)       # below the picture
const AWAY_TURN := Vector3(0.1, -0.2, 0.1)
const GUN_AT := Vector3(-0.22, 0.12, 0.0)   # held so its open cylinder faces up
const GUN_TURN := Vector3(0.3, 0.35, 0.0)
const POUR_TURN := Vector3(0.0, -0.27, 0.95)

const SPIN := 1.35

var _plate: Node3D
var _oil := MeshInstance3D.new()            # on the cylinder, around its axis
var _wet := StandardMaterial3D.new()


func model() -> String:
	return "gun_oil.glb"


## The game's beer can, mostly: picked up, its lid clicking (the pump's tik, and its lower tok) and a gulp from
## it, much higher, for the oil. The magnifier's knock is how hollow the tin is. Cut any shorter, a layer
## fades before it's heard, and from 1.497 the gulp doesn't start where it should.
func sounds() -> Dictionary:
	return {
		"in": [[0.0, A + "pick up beer.ogg", 0.03, 0.4, 1.0, 11.0], [0.05, A + "place down beer.ogg", 0.098, 0.1, 0.9, 7.0]],
		"tik": [[0.0, A + "player use beer.ogg", 0.98, 0.085, 0.75, 5.0], [0.0, A + "pick up magnifier.ogg", 0.17, 0.09, 1.4, 5.0],
			[0.045, A + "player use beer.ogg", 1.49, 0.055, 1.9, -3.0]],
		"tok": [[0.0, A + "player use beer.ogg", 1.06, 0.12, 0.6, 8.0], [0.0, A + "pick up magnifier.ogg", 0.17, 0.12, 1.0, 6.0]],
	}


func seconds() -> float:
	return 2.9


func assemble() -> void:
	var can := add(prop, "can")
	can.position -= MIDDLE
	_plate = add(prop, "plate")
	_plate.position -= MIDDLE
	_build_oil()


func use(_result: Dictionary) -> void:
	prop.position = AWAY
	prop.rotation = AWAY_TURN
	prop.show()
	sound("in")
	move(hold, GUN_AT, GUN_TURN, 0.3)
	move(prop, _touching(0.35), POUR_TURN * 0.85, 0.42, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	await wait(0.08)
	gun.swing_out()
	await wait(0.36)
	await move(prop, _touching(0.0), POUR_TURN, 0.14, Tween.TRANS_QUAD, Tween.EASE_IN)
	await _pump(0.0, 0.4)
	await _pump(0.4, 1.0)
	move(prop, AWAY, AWAY_TURN, 0.42, Tween.TRANS_QUAD, Tween.EASE_IN)
	await wait(0.16)
	_fling()
	await gun.spin(24, SPIN)
	gun.swing_in()
	await move(hold, Vector3.ZERO, Vector3.ZERO, 0.18)
	prop.hide()
	await wait(0.1) # it stays up for a moment


func moments() -> Array:
	return [0.7, 1.0, 1.6]


# --- The can -----------------------------------------------------------------------------------------------------

## Where the can is when its spout is `off` from the metal.
func _touching(off: float) -> Vector3:
	var pose := Transform3D(Basis.from_euler(GUN_TURN), GUN_AT)
	var out := Vector3(0, cos(OILED_ANGLE), sin(OILED_ANGLE))
	var spot := pose * (_axis() + Vector3(OILED_X, 0, 0) + out * CYLINDER_R)
	return spot + pose.basis * out * (off + RIM) + Vector3(off, 0, 0) - Basis.from_euler(POUR_TURN) * (TIP - MIDDLE)


## The middle of the cylinder when it's out, on the gun as it's held.
static func _axis() -> Vector3:
	var hinge := Vector3(0, -0.42, 0.085)
	return hinge + Vector3(0, 0.42, -0.085).rotated(Vector3.RIGHT, Revolver.SWING_ANGLE)


## Down and up, and the oil gets from one point of its way to another.
func _pump(from: float, to: float) -> void:
	sound("tik")
	var down := create_tween().set_parallel()
	down.tween_property(_plate, "rotation:z", PRESSED, 0.06)
	down.tween_method(_flow, from, to, 0.24)
	await wait(0.15)
	sound("tok")
	create_tween().tween_property(_plate, "rotation:z", 0.0, 0.07)
	await wait(0.1)


# --- The oil -------------------------------------------------------------------------------------------------------

const LONG := 12  # how finely it's cut, down and across
const WIDE := 6


func _build_oil() -> void:
	_wet.albedo_color = Color(0.035, 0.02, 0.009)
	_wet.roughness = 0.16
	_oil.mesh = ImmediateMesh.new()
	_oil.position = _axis()
	_oil.hide()
	hold.add_child(_oil)


## A run of it down the side, fat at the end. 0: nothing yet, 1: all the way.
func _flow(t: float) -> void:
	_oil.visible = t > 0.0
	var mesh: ImmediateMesh = _oil.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _wet)
	for i in LONG:
		for k in WIDE:
			for corner in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				_wet_point(t, float(i + corner[0]) / LONG, (k + corner[1]) * 2.0 / WIDE - 1.0)
	mesh.surface_end()


## `along`: 0 at the spout to 1 at the bottom of the run; `across` it from -1 to 1.
func _wet_point(t: float, along: float, across: float) -> void:
	var grown := minf(1.0, t * 5.0)
	var angle := lerpf(OILED_ANGLE - 0.12 * grown, lerpf(OILED_ANGLE + 0.14, RUN_ANGLE, t), along)
	var fat := lerpf(0.03, 0.062, along * along) * grown * sqrt(maxf(0.0, 1.0 - pow(absf(along * 2.0 - 1.0), 9.0)))
	var out := Vector3(0, cos(angle), sin(angle))
	var high := 0.45 * fat * (1.0 - across * across)
	_oil.mesh.surface_set_normal((out + Vector3(across * 0.9, 0, 0)).normalized())
	_oil.mesh.surface_add_vertex(Vector3(OILED_X + across * fat, 0, 0) + out * (CYLINDER_R + 0.002 + high))


## The spin takes it, and the gun jerks with the flick.
func _fling() -> void:
	var jerk := create_tween().set_trans(Tween.TRANS_SINE)
	jerk.tween_property(hold, "rotation:x", GUN_TURN.x + 0.1, 0.06)
	jerk.tween_property(hold, "rotation:x", GUN_TURN.x, 0.22)
	var tw := create_tween()
	tw.tween_property(_oil, "rotation:x", 1.2, 0.09)
	tw.tween_callback(func():
		_oil.hide()
		_oil.rotation.x = 0.0)
