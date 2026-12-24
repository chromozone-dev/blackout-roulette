## The revolver in one player's hands: up from the table, to their own head, and back. It moves along
## poses of its own, in step with the game's shotgun animations, which go on underneath.
##
## The space is the player's side of the table: they sit at +X looking towards -X, and -Z is to their right.
extends "revolver.gd"

const Poses = preload("../../fx/poses.gd")

const RIG := "shotgun secondary parent/shotgun visible model parent/shotgun kickback parent"
const HAND := "main parent hand_shotgun holding R"
const HOLDING := "parent hand R_shotgun holding"
const GRABBING := "parent hand R_shotgun_grabbing"
const TP_PICK_UP := "pick up shotgun thirdperson"

## Where table_gun.gd leaves it on your turn: on its side, muzzle away from you.
const LAID := [Vector3(-0.094, 0.87, -0.164), Vector3(-1, 0.03, -0.035), Vector3(-0.035, 0, 1)]
## Up from there before it comes to you, and the same way back: there may be things around it on the table.
const OVER := [Vector3(0.8, 7.0, 0.0)]

## First person. The camera's at (14.19, 8.56, 0).
const FP_HOLD := [Vector3(11.0, 6.7, -1.5), Vector3(-0.9, 0.35, 0.25), Vector3(0.35, 1, 0)]
const FP_AIM := [Vector3(11.1, 6.55, 0.0), Vector3(0.84, 0.5, 0.0), Vector3(-0.5, 0.84, 0)]
## Third person: beside the head, muzzle to the temple.
const TP_HOLD := [Vector3(10.8, 4.2, -1.4), Vector3(-0.8, 0.5, 0.2), Vector3(0.5, 0.8, 0)]
const TP_AIM := [Vector3(12.6, 5.9, -4.0), Vector3(0.05, 0.08, 1), Vector3(0, 1, 0)]
const TP_FALLEN := [Vector3(12.0, -4.0, -3.0), Vector3(0, -1, 0.3), Vector3(1, 0, 0)]

## The hand's place on the grip, in the revolver's space.
const GRIP := [Vector3(-8.0, 174.3, -7.7), Vector3(0.335, -1.284, 1.901)] # degrees, position
const IN_FIST := 0.6 # how thick the grip is there: slimmed()
const FINGER_BACK := 0.27 # and how far back its index finger goes: on_trigger()

const TO_ACT := 0.45 # seconds from the table to an item's act, and back
const ACT_TURN := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)) # there its muzzle points left

const COCK_AT := 0.95 # seconds into the shot; the game's shot goes off at 1.6
const BACK_AT := 2.0

var _props            # MP_UserInstanceProperties
var _hand: Node3D     # the game's hand on the gun, if anyone can see it
var _keys: Array = [[0.0] + LAID]
var _t := 0.0
var _kick := 0.0
var _hold: Node3D     # an item's act is moving it
var _lent := 0.0      # how much: 0 on the table, 1 where the act has it
var _last := Transform3D.IDENTITY
var _grip := Transform3D(Basis.from_euler(GRIP[0] * PI / 180.0), GRIP[1])


## Takes the shotgun's place in its parent. False if the game's scene isn't what we know.
func settle(looks, props) -> bool:
	_props = props
	var top: Node = get_parent()
	var rig := top.get_node_or_null(RIG)
	if rig == null:
		return false
	_hand = rig.get_node_or_null(HAND)
	if _hand == null or not _hand.has_node(HOLDING) or not _hand.has_node(GRABBING):
		return false
	var layers := 1
	for m in rig.find_children("*", "GeometryInstance3D", true, false):
		if _hand.is_ancestor_of(m):
			continue
		if m is MeshInstance3D and m.name == "shotgun mesh_base":
			layers = m.layers
		looks.hide_mesh(m)
	for m in find_children("*", "MeshInstance3D", true, false):
		m.layers = layers
	if not props.is_active: # you never see a hand on your own
		_parts.frame.mesh = slimmed(_parts.frame.mesh)
		for m in _hand.find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null:
				looks.change(m, "mesh", on_trigger(m.mesh, _grip * _hand.global_transform.affine_inverse() * m.global_transform))
	var gun = props.shotgun
	for s in [gun.speaker_shotgun_foley_firstperson, gun.speaker_shotgun_foley_thirdperson, gun.speaker_blank, gun.speaker_live]:
		looks.hush(s)
	sounds.bus = gun.speaker_live.bus
	var ejector = props.shell_ejection
	if ejector != null and ejector.shell_branch != null:
		looks.hide_mesh(ejector.shell_branch.shell)
		looks.hush(ejector.speaker_shell_drop)
	# One hand's enough: the left one stays on the table, and the right one holds on to ours.
	return looks.own_animation(gun.animator_shotgun_thirdperson, TP_PICK_UP, func(a: Animation):
		for t in range(a.get_track_count() - 1, -1, -1):
			var path := String(a.track_get_path(t))
			if "hand L" in path or path.ends_with(HAND + ":position") or path.ends_with(HAND + ":rotation"):
				a.remove_track(t))


## The game's hand is closed around the shotgun's thin fore-end, so the grip would stick out through the
## back of it. Inside a fist nobody can tell it's thinner.
static func slimmed(frame: Mesh) -> ArrayMesh:
	return _reshaped(frame, func(v: Vector3) -> Vector3:
		v.x *= lerpf(1.0, IN_FIST, smoothstep(0.35, 0.7, -v.y) * smoothstep(0.75, 0.95, v.z))
		return v)


## Its index finger went around the fore-end too, which is right through the front of the trigger guard. This
## brings it back inside, onto the trigger. `to_gun`: from the hand's space to the revolver's.
static func on_trigger(hand: Mesh, to_gun: Transform3D) -> ArrayMesh:
	var back := to_gun.affine_inverse()
	return _reshaped(hand, func(v: Vector3) -> Vector3:
		var at := to_gun * v
		at.z += FINGER_BACK * smoothstep(0.75, 0.1, at.z) * smoothstep(-1.0, -0.92, at.y)
		return back * at)


## A copy with every corner moved.
static func _reshaped(mesh: Mesh, move: Callable) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in at.size():
			at[k] = move.call(at[k])
		arrays[Mesh.ARRAY_VERTEX] = at
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out


## Where it goes, for _keys.
static func way(what: String, first_person: bool) -> Array:
	var hold := FP_HOLD if first_person else TP_HOLD
	var aim := FP_AIM if first_person else TP_AIM
	match what:
		"pick up": return [[0.4] + LAID, [1.15] + hold + OVER]
		"drop": return [[0.0] + hold, [0.35] + LAID + OVER]
	return [[0.0] + hold, [0.8] + aim, [BACK_AT] + aim, [BACK_AT + 0.6] + hold, [3.0] + hold, [3.55] + LAID + OVER]


func move(what: String) -> void:
	_t = 0.0
	_keys = way(what, _props.is_active)
	match what:
		"pick up":
			_after(0.4, sounds.play.bind(self, "pick"))
		"drop":
			_after(0.25, sounds.play.bind(self, "pick", -4.0, 0.85))
		"shoot":
			_after(COCK_AT, cock)
			_after(3.4, sounds.play.bind(self, "pick", -4.0, 0.85))


## The game's shot goes off a moment from now.
func pull_trigger(live: bool) -> void:
	put(on_top(), LIVE if live else EMPTY)
	await pull()
	put(on_top(), EMPTY) # nobody gets to count what's left
	if live:
		_kick = 1.0
		if not _props.is_active:
			_keys = [[_t] + TP_AIM, [_t + 0.12] + TP_AIM, [_t + 0.45] + TP_FALLEN]


## For an item's act (sdk/fx/act.gd): up from the table to `hold`, and with null back again.
func lend(hold: Node3D) -> void:
	_hold = hold
	_keys = [[0.0] + LAID]
	if hold != null:
		_lent = 0.0
		_show_mine(true)
		sounds.play(self, "pick")
		return
	await get_tree().create_timer(TO_ACT, false).timeout
	if _hold == null and is_inside_tree():
		sounds.play(self, "pick", -4.0, 0.85)
		_show_mine(false)


## This one instead of the one on the table, and the hand around it, as the game does for its own items.
func _show_mine(mine: bool) -> void:
	_props.shotgun.SetShotgunVisible_Global(not mine)
	_props.shotgun.SetShotgunVisible_Local(mine)
	_take_in_hand(mine)


func _take_in_hand(mine: bool) -> void:
	if not _props.is_active:
		_props.hands.hand_parent_R.visible = not mine
		_hand.visible = mine
		_hand.get_node(HOLDING).visible = mine # its picking it up shows these two itself
		_hand.get_node(GRABBING).visible = not mine


func _after(seconds: float, what: Callable) -> void:
	var now := _keys
	await get_tree().create_timer(seconds, false).timeout
	if _keys == now and is_inside_tree():
		what.call()


func _process(delta: float) -> void:
	_t += delta
	transform = Poses.at(_keys, _t)
	_lent = move_toward(_lent, 1.0 if _hold != null else 0.0, delta / TO_ACT)
	if _hold != null:
		_last = _hold.global_transform.orthonormalized() * Transform3D(ACT_TURN, Vector3.ZERO)
	if _lent > 0.0:
		global_transform = global_transform.interpolate_with(_last, smoothstep(0.0, 1.0, _lent))
	_recoil(delta)
	_carry_hand()


func _recoil(delta: float) -> void:
	if _kick > 0.0:
		_kick = maxf(_kick - delta / 0.5, 0.0)
		transform *= Transform3D(Basis(Vector3.RIGHT, 0.5 * _kick * _kick), Vector3(0, 0, 0.5 * _kick * _kick))


func _carry_hand() -> void:
	if _hand != null and _hand.is_visible_in_tree():
		_hand.global_transform = global_transform * _grip
