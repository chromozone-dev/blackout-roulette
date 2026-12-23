## Someone else's hand around the cards they hold: the game's own, borrowed from where it hovers next to the table. You
## never see your own.
extends Node

const REACH := 0.25 # seconds
const POSE := "hand parent_R_grabbing generic_pinch"
## How it lies on the palm, which is fan.gd's: degrees and place, fitted to the pose.
const LIES := [Vector3(0, 0, 0), Vector3(0.25, -1.3, -0.2)]

var holding := false

var _palm: Node3D
var _hand: Node3D
var _home := Transform3D.IDENTITY
var _resting: Node3D
var _closed: Node3D
var _there := 0.0


## False if the game's hands aren't where they were (game update?): then the cards float.
func setup(props, palm: Node3D) -> bool:
	_palm = palm
	_hand = props.hands.hand_parent_R
	_resting = props.hands.hand_parent_default_R
	if _hand == null or _resting == null:
		return false
	_closed = _resting.get_parent().get_node_or_null(POSE)
	_home = _hand.transform
	return _closed != null


func _exit_tree() -> void:
	if _there > 0.0 and is_instance_valid(_hand):
		_hand.transform = _home
		_close(false)


func _process(delta: float) -> void:
	if _there == 0.0 and not holding:
		return
	if not is_instance_valid(_hand):
		_there = 0.0
		holding = false
		return
	_there = move_toward(_there, 1.0 if holding else 0.0, delta / REACH)
	_close(_there > 0.4)
	var home: Transform3D = _hand.get_parent().global_transform * _home
	var on: Transform3D = _palm.global_transform.orthonormalized() * Transform3D(Basis.from_euler(LIES[0] * PI / 180.0), LIES[1])
	_hand.global_transform = home.interpolate_with(Transform3D(on.basis.scaled(home.basis.get_scale()), on.origin), smoothstep(0.0, 1.0, _there))


func _close(on: bool) -> void:
	_resting.visible = not on
	_closed.visible = on
