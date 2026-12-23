## The Toe Tag: held up by its string for a moment, so you can read whose turn it is (NEXT), then ready while you pick
## (sdk/gun/items/pick_stage.gd). It goes across the table and comes down in front of them, and there it stays: tag_on_table.gd.
extends "../../../sdk/fx/act.gd"

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"

const PIVOT := Vector3(0, 0.98, 0)   # the end of its string, from the middle of the card

# Where that is, in front of you. At the origin's depth the picture is the same height whatever the camera (pick_stage.gd).
const BELOW := Vector3(1.9, -2.0, 0.0)
const SHOWN := Vector3(0.3, 1.1, 0.0)
const READY := Vector3(1.65, -0.08, 0.0)
# And in someone else's hand, turned to the rest of the table.
const THEIR_HOME := Vector3(2.0, -0.2, 2.4)
const THEIR_SHOWN := Vector3(0.95, 0.75, 0.2)
const THEIR_READY := Vector3(1.05, 0.45, 0.5)

# When, in seconds.
const UP := 0.42
const READ := 1.15
const OFFERED := 1.5
const FLIGHT := 0.55
const HIGH := 1.5                    # how far over a straight line it flies

# The string: the card hangs back when the hand moves, and swings when it stops.
const DRAG := 0.085                  # radians for every unit a second
const MOST := 0.6
const STIFF := 75.0
const DAMP := 5.0


var _hang := Node3D.new()            # the card and its string, from the end of that
var _was := Vector3.ZERO
var _swing := Vector2.ZERO
var _speed := Vector2.ZERO
var _age := 0.0
var _straight := false               # it's on its way: it doesn't hang any more


func model() -> String:
	return "toe_tag.glb"


func with_gun() -> bool:
	return false


func seconds() -> float:
	return OFFERED + 0.45 + FLIGHT + 0.6


func moments() -> Array:
	return [0.8, 1.7, 2.2, 2.75]


func sounds() -> Dictionary:
	var slide := I + "mp_place down item id 4 cigarettes.ogg" # 0.02 to 0.16: an even swish (liars_deck/table/card_sounds.gd)
	var grab := M + "mp_item grab1.ogg"                       # 0.05 to 0.22: a softer one
	var tap := M + "mp_item grab2.ogg"                        # 0.06 to 0.15: a short, hard one
	var soft := A + "check item_place down.ogg"               # something soft on the table
	return {
		"up": [[0.0, grab, 0.04, 0.2, 1.0, 3.0], [0.1, slide, 0.02, 0.12, 0.8, 0.0]],
		"ready": [[0.0, slide, 0.05, 0.1, 0.75, -4.0]],
		"away": [[0.0, grab, 0.08, 0.14, 1.15, 3.0], [0.02, slide, 0.03, 0.1, 1.2, -2.0]],
		"land": [[0.0, tap, 0.062, 0.05, 1.0, 1.0], [0.0, soft, 0.028, 0.08, 1.0, 14.0], [0.015, slide, 0.09, 0.07, 0.95, -1.0]],
		"gone": [[0.0, slide, 0.02, 0.15, 0.8, 3.0], [0.08, grab, 0.06, 0.16, 0.95, 0.0]],
	}


func assemble() -> void:
	_hang.position = PIVOT
	prop.add_child(_hang)
	for name in ["tag", "loop"]:
		add(_hang, name).position -= PIVOT


## Leaning on its spool of string, the loop fallen back over that.
func standing() -> Node3D:
	var root := Node3D.new()
	add(root, "spool").position.z = SPOOL_Z
	var leaning := Basis(Vector3.RIGHT, -LEAN)
	var tag := add(root, "tag")
	tag.transform = Transform3D(leaning, leaning * Vector3(0, HALF, 0) + Vector3(0, 0, FOOT_Z))
	var loop := add(root, "loop")
	loop.transform = Transform3D(Basis(Vector3.RIGHT, -FLOPPED), tag.transform * loop.position)
	return root

const HALF := 0.65    # of the card's height
const SPOOL_Z := -0.15
const FOOT_Z := 0.4
const LEAN := 0.3
const FLOPPED := 2.12


func held() -> Node3D:
	var root := Node3D.new()
	for name in ["tag", "loop"]:
		add(root, name)
	return root


## The right hand has the string between two fingers; for the left it's over the first one. The card's turned to the table.
func grip(side: String) -> Transform3D:
	return Transform3D(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(-1.07, -0.75, 0.53) if side == "R" else Vector3(-0.86, -1.05, -0.36))


func pinched() -> bool:
	return true


## It hangs a good way down from the hand.
func reach() -> float:
	return 1.9


## Everything in one go, for the preview. In a match somebody has to be picked in the middle of it.
func use(_result: Dictionary) -> void:
	await offer()
	await wait(0.45)
	await place(global_transform * Transform3D(lying(), Vector3(-0.9, -1.35, -2.2)))
	await wait(0.6)
	prop.hide()


## Up, a moment to read it, and ready.
func offer() -> void:
	_straight = false
	_swing = Vector2.ZERO
	_speed = Vector2.ZERO
	var facing := Vector3(0, PI if theirs else 0.0, 0)
	var from := THEIR_HOME if theirs else BELOW
	var shown := THEIR_SHOWN if theirs else SHOWN
	_put(from, facing)
	_was = prop.transform * PIVOT
	prop.show()
	sound("up")
	await _bring(from, shown, facing, facing, UP, Tween.EASE_OUT)
	await wait(READ - UP)
	sound("ready")
	await _bring(shown, THEIR_READY if theirs else READY, facing, facing + Vector3(0, 0.0 if theirs else -0.25, 0), OFFERED - READ, Tween.EASE_IN_OUT)


## To its place on the table, in the world.
func place(there: Transform3D) -> void:
	_straight = true
	var from := prop.global_transform * _hang.transform * Transform3D(Basis.IDENTITY, -PIVOT)
	_hang.rotation = Vector3.ZERO
	prop.global_transform = from
	sound("away")
	var tw := create_tween()
	tw.tween_method(func(t: float): prop.global_transform = flight(from, there, t), 0.0, 1.0, FLIGHT)
	await tw.finished
	sound("land")


## Nobody's left to give it to.
func withdraw() -> void:
	var from := prop.transform * PIVOT
	await _bring(from, THEIR_HOME if theirs else BELOW, prop.rotation, prop.rotation, 0.35, Tween.EASE_IN)
	prop.hide()


## Lying on its back, its top away from +Z.
static func lying() -> Basis:
	return Basis(Vector3.RIGHT, -PI / 2)


static func flight(from: Transform3D, to: Transform3D, t: float) -> Transform3D:
	var turned := from.interpolate_with(to, smoothstep(0.0, 1.0, t))
	turned.origin = from.origin.lerp(to.origin, 1.0 - pow(1.0 - t, 1.6)) + Vector3(0, HIGH * 4.0 * t * (1.0 - t) * (1.0 - 0.5 * t), 0)
	return turned


func _process(delta: float) -> void:
	if not prop.visible or _straight or delta <= 0.0:
		return
	_age += delta
	var at := prop.transform * PIVOT
	var moved := prop.transform.basis.inverse() * (at - _was) / delta
	_was = at
	var want := Vector2(clampf(-moved.x * DRAG, -MOST, MOST), clampf(moved.z * DRAG, -MOST, MOST))
	for i in 4: # in small steps, or it runs away with itself at a low frame rate
		_speed += ((want - _swing) * STIFF - _speed * DAMP) * delta / 4.0
		_swing += _speed * delta / 4.0
	_hang.rotation = Vector3(_swing.y + 0.02 * sin(_age * 1.7), 0.09 * sin(_age * 1.1), _swing.x + 0.025 * sin(_age * 2.1))


## By the end of the string: that's where it's held.
func _put(at: Vector3, turned: Vector3) -> void:
	var basis_ := Basis.from_euler(turned)
	prop.transform = Transform3D(basis_, at - basis_ * PIVOT)


func _bring(from: Vector3, to: Vector3, turned: Vector3, turn_to: Vector3, in_seconds: float, ease: Tween.EaseType) -> void:
	var tw := create_tween()
	tw.tween_method(func(t: float): _put(from.lerp(to, t), turned.lerp(turn_to, t)), 0.0, 1.0, in_seconds).set_trans(Tween.TRANS_QUAD).set_ease(ease)
	await tw.finished
