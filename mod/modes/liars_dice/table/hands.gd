## Someone else's hands on their cup: one holds it by its closed end, and while it's shaken the other one lies over
## its mouth. They're the game's own hands, borrowed from where they hover next to the table. You never see your own.
extends Node

const Cup = preload("cup.gd")

const REACH := 0.2                          # seconds
const SIDES := ["R", "L"]
## Which of the game's hands (it has one for every way to hold something): the one that hovers, or another next to it.
const POSES := ["hand parent_R_grabbing generic", ""]
const TURNED := [0.35, -0.35]               # which way they come from, the right one first
## How they lie on the cup's end, which faces +X: in the space of the hand's skeleton, where its fingers point to +Y and its
## palm to -X. Worked out so that they touch the cup and nothing goes through it, so it only fits these poses and Cup.HEIGHT.
const LIES := [[Vector3(0, 4.8, 0.7), Vector3(0.23, -0.51, -0.37)], [Vector3(0, 14.5, 27.6), Vector3(0.39, -1.58, -0.33)]]

var on_cup := 0 # how many hands should be there

var _cup: Cup
var _away := Vector3.FORWARD                # from its owner
var _hands: Array = []                      # [Node3D, where it's at home, how the model lies in it, how much it's on the cup, resting, holding]


## False if the game's hands aren't where they were (game update?): then the cup moves by itself.
func setup(props, cup: Cup) -> bool:
	_cup = cup
	_away = -cup.global_transform.basis.z.normalized()
	for i in SIDES.size():
		var hand: Node3D = props.hands.get("hand_parent_" + SIDES[i])
		var resting: Node3D = props.hands.get("hand_parent_default_" + SIDES[i])
		var holding: Node3D = resting
		if resting != null and POSES[i] != "":
			holding = resting.get_parent().get_node_or_null(POSES[i])
		var skeletons := holding.find_children("*", "Skeleton3D", true, false) if hand != null and holding != null else []
		skeletons = skeletons.filter(func(s): return ("instance_" + SIDES[i]) in String(s.get_path())) # there are both under each
		if skeletons.size() != 1:
			_hands.clear()
			return false
		_hands.append([hand, hand.transform, hand.global_transform.affine_inverse() * skeletons[0].global_transform, 0.0, resting, holding])
	return true


func _exit_tree() -> void:
	for h in _hands:
		if h[3] > 0.0 and is_instance_valid(h[0]):
			h[0].transform = h[1]
			_close(h, false)


func _process(delta: float) -> void:
	for i in _hands.size():
		var h: Array = _hands[i]
		if h[3] == 0.0 and on_cup <= i:
			continue
		if not is_instance_valid(h[0]):
			_hands.clear()
			return
		h[3] = move_toward(h[3], 1.0 if on_cup > i else 0.0, delta / REACH)
		_close(h, h[3] > 0.5)
		var home: Transform3D = h[0].get_parent().global_transform * h[1]
		var there: Transform3D = _on_cup(i, h[2]) * h[2].affine_inverse()
		h[0].global_transform = home.interpolate_with(there, smoothstep(0.0, 1.0, h[3])) if h[3] > 0.0 else home


## On its way there it closes: the game's other hand takes its place.
func _close(h: Array, on: bool) -> void:
	if h[4] != h[5]:
		h[4].visible = not on
		h[5].visible = on


## Where the hand's model goes: holding the closed end (0), or over the mouth (1).
func _on_cup(which: int, model: Transform3D) -> Transform3D:
	var body := _cup.body()
	var out := body.global_transform.basis.y.normalized() * (1.0 if which == 0 else -1.0)
	var fingers := _away - out * _away.dot(out)
	if fingers.length() < 0.05: # it's pointing right at its owner, or away
		fingers = Vector3.UP
	fingers = fingers.normalized().rotated(out, TURNED[which])
	var size: float = (_hands[which][0].get_parent().global_transform * _hands[which][1] * model).basis.x.length()
	var end := body.global_position + out * body.global_transform.basis.y.length() * Cup.HEIGHT / 2.0
	var lies: Array = LIES[which]
	return Transform3D(Basis(out, fingers, out.cross(fingers)).scaled(Vector3.ONE * size), end) \
		* Transform3D(Basis.from_euler(lies[0] * PI / 180.0, EULER_ORDER_ZYX), lies[1])
