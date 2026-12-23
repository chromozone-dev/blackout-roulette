## The Dentist's Mirror: held in front of the cylinder, where you'd see a bullet's nose. A tap on the steel, the
## picture swims into the glass, and there's the chamber you're about to pull: lead, or nothing.
##
## Only the player who looks gets to see it: on everyone else's screen the glass stays as dull as it is. The picture is one of two in the
## model (assets/src/dentists_mirror_model.py renders them from the revolver), so the gun on the screen shows nothing.
extends "../../../sdk/fx/act.gd"

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"

const GLASS := Vector3(0, 0.96, 0.075)   # its middle, from the grip's

const GUN_AT := Vector3(0.72, 0.3, -0.35) # its muzzle away from you, so you can't see into it yourself
const GUN_TURN := Vector3(0.12, -0.42, 0.0)
const BELOW := Vector3(-1.5, -2.9, 2.1)  # where the glass is before and after: out of the picture
const BELOW_TURN := Vector3(0.5, 0.2, -0.9)
const TAPS := Vector3(-0.36, 0.0, 1.62)  # it touches the cylinder here
const HELD := Vector3(-0.5, -0.05, 1.8)
const HELD_TURN := Vector3(-0.2, 0.3, -0.42)
# When it's somebody else: over the barrel, or it'd be behind the gun for whoever sits across from them.
const THEIR_BELOW := Vector3(-2.2, -0.9, 2.2)
const THEIR_TAPS := Vector3(-0.2, 0.85, 0.0)
const THEIR_HELD := Vector3(-0.3, 1.1, 0.25)
const THEIR_TURN := Vector3(-0.25, 0.25, -1.15)

## Where the picture starts from, and settles: how far off its middle, in pictures. It comes in from outside the cylinder:
## from any other side there'd be another chamber.
const FROM := Vector2(0.05, -0.24)
const BRIGHT := 1.25

# When, in seconds.
const TAP := 0.46
const CLEAR := 1.0                       # the picture's there
const LEAVE := 2.3
const END := 2.75

var _sights := {}                        # true: a live round, false: none


func model() -> String:
	return "dentists_mirror.glb"


func seconds() -> float:
	return END


func moments() -> Array:
	return [0.62, 1.3, 2.1]


func results() -> Array:
	return [{"live": true}, {"live": false}, {}]


func sounds() -> Dictionary:
	var ping := A + "grab3.ogg" # at 0.622 a small piece of metal rings out on its own
	var click := M + "mp_centerpiece latch open.ogg"
	return {
		"in": [[0.0, A + "pick up magnifier.ogg", 0.02, 0.22, 1.1, 6.0], [0.05, A + "pick up metal.ogg", 0.06, 0.1, 1.2, 4.0]],
		"tap": [[0.0, click, 0.204, 0.04, 1.5, 6.0], [0.0, ping, 0.62, 0.22, 1.35, 15.0], [0.11, click, 0.204, 0.03, 1.7, -2.0], [0.11, ping, 0.62, 0.08, 1.5, 7.0]],
		"out": [[0.0, A + "pick up magnifier.ogg", 0.16, 0.1, 0.95, 6.0], [0.06, A + "pick up metal.ogg", 0.06, 0.12, 0.95, 3.0]],
	}


func assemble() -> void:
	add(prop, "mirror")
	for live in [true, false]:
		var sight := add(prop, "live" if live else "empty")
		var mat: StandardMaterial3D = sight.mesh.surface_get_material(0).duplicate()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # it's light from somewhere else
		mat.albedo_color = Color(BRIGHT, BRIGHT, BRIGHT)
		sight.material_override = mat
		sight.hide()
		_sights[live] = sight
	add(prop, "smears").hide()


func standing() -> Node3D:
	var root := Node3D.new()
	add(root, "cup")
	add(root, "mirror").transform = STANDS
	return root


## Its end in the bottom of the cup, leaning on the rim.
const STANDS := Transform3D(Vector3(0.9807, -0.1808, 0.0739), Vector3(0.1865, 0.9792, -0.0798), Vector3(-0.0579, 0.092, 0.9941), Vector3(0.0, 0.566, -0.02))


func held() -> Node3D:
	var root := Node3D.new()
	add(root, "mirror")
	return root


## Where the game's magnifying glass has its handle.
func grip(side: String) -> Transform3D:
	if side == "R":
		return Transform3D(Vector3(-0.566, -0.8227, -0.0535), Vector3(-0.4263, 0.2365, 0.8731), Vector3(-0.7056, 0.517, -0.4846), Vector3(-1.2243, 0.3336, 0.3050))
	return Transform3D(Vector3(-0.4939, -0.8692, 0.0237), Vector3(-0.4859, 0.2533, -0.8365), Vector3(0.7211, -0.4247, -0.5475), Vector3(-1.0830, -0.2755, -0.2427))


func use(result: Dictionary) -> void:
	var sight: MeshInstance3D = _sights.get(result.get("live"))
	_look(sight, 0.0)
	var below := THEIR_BELOW if theirs else BELOW
	var taps := THEIR_TAPS if theirs else TAPS
	var held_at := THEIR_HELD if theirs else HELD
	var turned := THEIR_TURN if theirs else HELD_TURN
	_put(below, BELOW_TURN)
	prop.show()
	sound("in")
	move(hold, GUN_AT, GUN_TURN, 0.42)
	await _bring(below, taps, BELOW_TURN, turned + Vector3(0, 0.25, 0), TAP, Tween.EASE_OUT)
	sound("tap")
	if sight != null:
		sight.show()
		prop.get_node("smears").show()
	var look := create_tween()
	look.tween_method(func(t: float): _look(sight, t), 0.0, 1.0, CLEAR - TAP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _bring(taps, held_at, turned + Vector3(0, 0.25, 0), turned, CLEAR - TAP, Tween.EASE_IN_OUT)
	await _bring(held_at, held_at + Vector3(0.02, 0.03, 0.03), turned, turned + Vector3(0.03, -0.05, 0.02), LEAVE - CLEAR, Tween.EASE_IN_OUT)
	sound("out")
	move(hold, Vector3.ZERO, Vector3.ZERO, END - LEAVE)
	await _bring(held_at + Vector3(0.02, 0.03, 0.03), below, turned + Vector3(0.03, -0.05, 0.02), BELOW_TURN, END - LEAVE, Tween.EASE_IN)
	prop.hide()
	for each in _sights.values():
		each.hide()
	prop.get_node("smears").hide()


## The picture in the glass, 0: not there yet, to 1.
func _look(sight: MeshInstance3D, t: float) -> void:
	if sight != null:
		var off := FROM * (1.0 - t)
		sight.material_override.uv1_offset = Vector3(off.x, off.y, 0)


## By the glass, since that's what has to be in the right place.
func _put(glass: Vector3, turned: Vector3) -> void:
	var basis_ := Basis.from_euler(turned)
	prop.transform = Transform3D(basis_, glass - basis_ * GLASS)


func _bring(from: Vector3, to: Vector3, turned: Vector3, turn_to: Vector3, in_seconds: float, ease: Tween.EaseType) -> void:
	var tw := create_tween()
	tw.tween_method(func(t: float): _put(from.lerp(to, t), turned.lerp(turn_to, t)), 0.0, 1.0, in_seconds).set_trans(Tween.TRANS_QUAD).set_ease(ease)
	await tw.finished
