## Puts on an item's act (sdk/fx/act.gd) on this machine while the game waits for it to be used: in front of you
## if it's you, in their hands if it's somebody else, or on the table for everyone.
extends Node

const NewItem = preload("new_item.gd")
const Table = preload("../../table.gd")
const CloseLight = preload("../../fx/close_light.gd")

## Seconds: the gun comes up (or everyone looks at the table) before the act, and goes back after it.
const IN := 0.45
const OUT := 0.4

const HEIGHT := 3.6 # how much of the stage the camera sees, from top to bottom
## In a player's own space they sit at +X, looking towards -X.
const FACING := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
const THEIRS := Vector3(10.0, 3.4, 0.0) # below the face
const FLIPPED := Vector3(10.4, 3.6, 0.0) # where something comes from that ends up on the table
## The table's flat and empty here, between the gun and the tray. Everyone sees it on their own side.
const ON_TABLE := Vector3(4.35, 0.49, 0.0)

## The camera while it's on (table.gd's look()).
const CAMERA := "blackout stage"
const HANDS_FOV := 48.0
const TABLE_FOV := 42.0
const TABLE_FROM := Vector3(9.8, 5.2, 0.0)
const TABLE_TURN := Vector3(-36.0, 90.0, 0.0)

var _interaction # the game's MP_ItemInteraction
var _props       # MP_UserInstanceProperties
var _item        # act_item.gd
var _act         # sdk/fx/act.gd
var _held: Node3D # third person: what's in their hand, and the hand
var _hand: Node3D
var _hand_home := Transform3D.IDENTITY
var _to_hand := Transform3D.IDENTITY
var _grip := 0.0 # how much the hand follows it
var _carried := true # false: it's let go


static func length_of(act) -> float:
	return IN + act.seconds() + OUT


## `result`: what the host decided. `lend`: (props, hold) -> the gun, following `hold` until it's called with
## null; or null if there's none to lend.
static func play(session, interaction: Node, item, result: Dictionary, lend: Callable) -> void:
	var s := new()
	s._set_up(session, interaction, item)
	await s._until_playing()
	session.dev.act_snapshots(item.act, s._props)
	if s._act.stage() == s._act.TABLE:
		await s._on_the_table(session, result)
	else:
		await s._in_hands(result, lend)
	s.queue_free()


func _set_up(session, interaction: Node, item) -> void:
	name = "stage"
	_interaction = interaction
	_props = interaction.properties
	_item = item
	_act = item.act
	_act.bus = _props.shotgun.speaker_live.bus
	session.add_child(self)


# --- In somebody's hands ---------------------------------------------------------------------------------------

func _in_hands(result: Dictionary, lend: Callable) -> void:
	var mine: bool = _props.is_active
	var before: String = _props.cam.activeSocket
	_act.theirs = not mine
	if mine:
		var away := HEIGHT / 2.0 / tan(deg_to_rad(HANDS_FOV) / 2.0)
		_act.global_transform = _props.cam.cam.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -away))
		Table.look(_props, CAMERA, _props.cam.obj.position, _props.cam.obj.rotation_degrees, HANDS_FOV)
	else:
		_act.global_transform = Table.seat_of(_props) * Transform3D(FACING, THEIRS)
		_take_hand()
	_act.hold.transform = Transform3D.IDENTITY
	_act.gun = lend.call(_props, _act.hold)
	_paint(_layers())
	var gun_was := _light(_act.gun) if mine else {}
	await _wait(IN)
	await _act.use(result)
	lend.call(_props, null)
	_act.gun = null
	if mine:
		_props.cam.BeginLerp(before, true)
	await _wait(OUT)
	for m in gun_was:
		m.layers = gun_was[m]
	if _held != null:
		_give_hand_back()


## Lit like the gun next to it.
func _layers() -> int:
	if _act.gun != null:
		for m in _act.gun.find_children("*", "MeshInstance3D", true, false):
			return m.layers
	return _props.user_item_array_mesh_L[_item.id].layers


func _paint(layers: int) -> void:
	for m in _act.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers = layers


## Our own lights, for the act and the gun with it. Returns the gun's meshes and their layers before.
func _light(gun, energy := 1.0) -> Dictionary:
	for light in CloseLight.shine_on(_act, energy):
		tree_exiting.connect(light.queue_free)
	var was := {}
	for m in gun.find_children("*", "VisualInstance3D", true, false) if gun != null else []:
		if not m is Light3D:
			was[m] = m.layers
			m.layers |= CloseLight.OURS
	for m in _act.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= CloseLight.OURS
	return was


func _take_hand() -> void:
	var right: bool = _act.pinched()
	_held = _props.user_item_array_mesh_R[_item.id] if right else _props.user_item_array_mesh_L[_item.id]
	_hand = _props.hands.hand_parent_R if right else _props.hands.hand_parent_L
	_hand_home = _hand.transform
	_to_hand = (_hand.global_transform.affine_inverse() * _held.global_transform).affine_inverse()


func _give_hand_back() -> void:
	_hand.transform = _hand_home
	_props.hands.ResetItemHands()
	_props.user_item_array_hand_R[_item.id].hide() # the game forgets this one


## The hand carries what the act moves, for as long as there's something to see.
func _process(delta: float) -> void:
	if not is_instance_valid(_held): # nor if they've left the match
		return
	var there: bool = _act.prop.visible and _carried
	_grip = move_toward(_grip, 1.0 if there else 0.0, delta / 0.2)
	if _act.prop.visible:
		_held.hide() # the act shows its own
	var home: Transform3D = _hand.get_parent().global_transform * _hand_home
	var at: Transform3D = _act.prop.global_transform * _to_hand
	_hand.global_transform = home.interpolate_with(at, smoothstep(0.0, 1.0, _grip))


# --- On the table --------------------------------------------------------------------------------------------------

## Everyone looks at it on their own side.
func _on_the_table(session, result: Dictionary) -> void:
	var me = session.table.props(session.table.local_socket())
	var mine := Table.seat_of(me if me != null else _props)
	_act.global_transform = mine * Transform3D(FACING, ON_TABLE)
	if "from" in _act:
		_act.from = _act.global_transform.affine_inverse() * (Table.seat_of(_props) * FLIPPED)
	_paint(_props.user_item_array_mesh_L[_item.id].layers)
	if not _props.is_active:
		_props.hands.ResetItemHands()
	var before := ""
	if me != null:
		before = me.cam.activeSocket
		Table.look(me, CAMERA, TABLE_FROM, TABLE_TURN, TABLE_FOV)
	await _wait(IN)
	await _act.use(result)
	if me != null:
		me.cam.BeginLerp(before, true)
	await _wait(OUT)


# --- Waiting -----------------------------------------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _until_playing() -> void:
	await until_picked_up(_interaction, _item.id)


## The game first has the item picked up: this is over when it's in their hand.
static func until_picked_up(interaction: Node, id: int) -> void:
	var first: bool = interaction.properties.is_active
	var anim: String = (NewItem.FP_ANIM if first else NewItem.TP_ANIM) % id
	var tree := interaction.get_tree()
	var waited := 0.0
	while is_instance_valid(interaction) and waited < 4.0:
		var animator: AnimationPlayer = interaction.animator_items_firstperson if first else interaction.animator_items_thirdperson
		if animator.current_animation == anim:
			return
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
