## Someone else's hands, borrowed from where the game has them hover next to the table. On their cup: one holds it by its
## closed end, and while it's shaken the other one lies over its mouth. Or on what they're using. You never see your own.
extends Node

const Cup = preload("cup.gd")
const Items = preload("../items/catalog.gd")

const REACH := 0.2                          # seconds
const SIDES := ["R", "L"]
## Which of the game's hands (it has one for every way to hold something): the one that hovers, or another next to it.
const POSES := ["hand parent_R_grabbing generic", ""]
const CLASP := "hand parent_R_grabbing generic_cylinder" # wider open: the right one's, for what it doesn't fit around
const TURNED := [0.35, -0.35]               # which way they come from, the right one first
## How they lie on the cup's end, which faces +X: in the space of the hand's skeleton, where its fingers point to +Y and its
## palm to -X. Worked out so that they touch the cup and nothing goes through it, so it only fits these poses and Cup.HEIGHT.
const LIES := [[Vector3(0, 4.8, 0.7), Vector3(0.23, -0.51, -0.37)], [Vector3(0, 14.5, 27.6), Vector3(0.39, -1.58, -0.33)]]

## And on an item, in the space of the act's `prop`: is it the fist (or the clasp), where that closes, which way its fingers
## point, and its thumb. The board is held by its edge, thumb on your side; the pliers with a handle in the palm.
const HOLDS := {
	Items.PEEPHOLE: [false, Vector3(-0.52, -0.2, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	Items.RABBITS_FOOT: [true, Vector3(0, 0.05, 1.0), Vector3(-0.5, -0.85, 0), Vector3(0, 0, -1)],
	Items.PLIERS: [true, Vector3(0, 0, 1.25), Vector3(0, -1, 0), Vector3(0, 0, -1)],
}
## The middle of what the fist is around, and where a board's edge goes in the clasp: in the hand's own space.
const IN_FIST := Vector3(-0.5, 1.9, -0.2)
const IN_CLASP := Vector3(-0.12, 1.93, -0.2)
const BEER := 5

enum { HOME, CUP, THING }


class Borrowed:
	extends RefCounted
	var node: Node3D             # the game's, with a hand for every pose in it
	var home: Transform3D        # where it hovers
	var model: Transform3D       # how the hand that holds a cup lies in it
	var clasp: Transform3D       # and the one that's wider open
	var shows: Array             # what's to be seen: at HOME, on the CUP, with a THING
	var goal := HOME
	var before := HOME
	var from: Transform3D
	var there := 1.0             # 0 where it set out from, 1 at its goal


var on_cup := 0                  # how many hands should be there

var _cup: Cup
var _act = null                  # items/cup_act.gd: the right one holds its prop for as long as it's to be seen
var _holds: Array = []
var _away := Vector3.FORWARD     # from its owner
var _clasp: Node3D
var _hands: Array[Borrowed] = []


## False if the game's hands aren't where they were (game update?): then the cup moves by itself.
func setup(props, cup: Cup) -> bool:
	_cup = cup
	_away = -cup.global_transform.basis.z.normalized()
	for i in SIDES.size():
		var h := Borrowed.new()
		h.node = props.hands.get("hand_parent_" + SIDES[i])
		var resting: Node3D = props.hands.get("hand_parent_default_" + SIDES[i])
		var holding: Node3D = resting
		if resting != null and POSES[i] != "":
			holding = resting.get_parent().get_node_or_null(POSES[i])
		var clasp: Node3D = resting.get_parent().get_node_or_null(CLASP) if i == 0 and resting != null else resting
		if h.node == null or _skeleton(holding, SIDES[i]) == null or _skeleton(clasp, SIDES[i]) == null:
			_hands.clear()
			return false
		var into := h.node.global_transform.affine_inverse()
		h.home = h.node.transform
		h.model = into * _skeleton(holding, SIDES[i]).global_transform
		h.clasp = into * _skeleton(clasp, SIDES[i]).global_transform
		h.shows = [resting, holding, clasp]
		if i == 0:
			_clasp = clasp
		_hands.append(h)
	props.user_item_array_mesh_R[BEER].hide() # the clasp has one in it, and the game forgets to hide that
	return true


static func _skeleton(hand: Node3D, side: String) -> Node3D:
	if hand == null:
		return null
	var all := hand.find_children("*", "Skeleton3D", true, false).filter(func(s): return ("instance_" + side) in String(s.get_path()))
	return all[0] if all.size() == 1 else null # there are both under each


## They're using this.
func hold(key: String, act) -> void:
	_act = act
	_holds = HOLDS[key]
	if not _hands.is_empty():
		_hands[0].shows[THING] = _hands[0].shows[CUP] if _holds[0] else _clasp


func _exit_tree() -> void:
	for h in _hands:
		if is_instance_valid(h.node) and (h.goal != HOME or h.there < 1.0):
			h.node.transform = h.home
			_show(h, HOME)


func _process(delta: float) -> void:
	for i in _hands.size():
		var h := _hands[i]
		var goal := CUP if on_cup > i else HOME
		if i == 0 and is_instance_valid(_act) and _act.prop.is_visible_in_tree():
			goal = THING
		if goal == h.goal and goal == HOME and h.there == 1.0:
			continue
		if not is_instance_valid(h.node):
			_hands.clear()
			return
		if goal != h.goal:
			h.before = h.goal
			h.goal = goal
			h.from = h.node.global_transform
			h.there = 0.0
		h.there = move_toward(h.there, 1.0, delta / REACH)
		_show(h, h.goal if h.there > 0.5 else h.before)
		h.node.global_transform = h.from.interpolate_with(_place(i), smoothstep(0.0, 1.0, h.there))


## On its way there it closes: the game's other hand takes its place.
func _show(h: Borrowed, goal: int) -> void:
	for other in h.shows:
		other.visible = other == h.shows[goal]


func _place(i: int) -> Transform3D:
	var h := _hands[i]
	match h.goal:
		CUP: return _on_cup(i, h.model) * h.model.affine_inverse()
		THING: return _on_thing(h)
	return h.node.get_parent().global_transform * h.home


func _on_thing(h: Borrowed) -> Transform3D:
	var model := h.model if _holds[0] else h.clasp
	var fingers: Vector3 = _holds[2].normalized()
	var thumb: Vector3 = _holds[3].normalized()
	var turned: Basis = _act.prop.global_transform.basis.orthonormalized() * Basis(fingers.cross(thumb), fingers, thumb)
	var size: float = (h.node.get_parent().global_transform * h.home * model).basis.x.length()
	return Transform3D(turned.scaled(Vector3.ONE * size), _act.prop.global_transform * _holds[1]) \
		* Transform3D(Basis.IDENTITY, -(IN_FIST if _holds[0] else IN_CLASP)) * model.affine_inverse()


## Where the hand's model goes: holding the closed end (0), or over the mouth (1).
func _on_cup(which: int, model: Transform3D) -> Transform3D:
	var body := _cup.body()
	var out := body.global_transform.basis.y.normalized() * (1.0 if which == 0 else -1.0)
	var fingers := _away - out * _away.dot(out)
	if fingers.length() < 0.05: # it's pointing right at its owner, or away
		fingers = Vector3.UP
	fingers = fingers.normalized().rotated(out, TURNED[which])
	var size: float = (_hands[which].node.get_parent().global_transform * _hands[which].home * model).basis.x.length()
	var end := body.global_position + out * body.global_transform.basis.y.length() * Cup.HEIGHT / 2.0
	var lies: Array = LIES[which]
	return Transform3D(Basis(out, fingers, out.cross(fingers)).scaled(Vector3.ONE * size), end) \
		* Transform3D(Basis.from_euler(lies[0] * PI / 180.0, EULER_ORDER_ZYX), lies[1])
