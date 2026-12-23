## Puts on an item's act (sdk/fx/act.gd) on this machine while the game waits for it to be used: in front of you
## if it's you, in their hands if it's somebody else, or on the table for everyone.
extends Node

const NewItem = preload("new_item.gd")
const Table = preload("../../table.gd")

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

## The game hardly lights what's right in front of you, so this brings its own: [place on the stage, colour, energy].
## Only things on OURS get any of it.
const OURS := 1 << 19
const LIGHTS := [
	[Vector3(0.6, 3.0, 2.0), Color(1.0, 0.86, 0.7), 1.0],
	[Vector3(0.5, 1.2, 4.6), Color(1.0, 0.88, 0.8), 0.9], # from next to your eyes
	[Vector3(-2.6, 1.2, -2.4), Color(0.8, 0.85, 1.0), 0.6],
]

var _interaction # the game's MP_ItemInteraction
var _props       # MP_UserInstanceProperties
var _item        # act_item.gd
var _act         # sdk/fx/act.gd
var _held: Node3D # third person: what's in their hand, and the hand
var _hand: Node3D
var _hand_home := Transform3D.IDENTITY
var _to_hand := Transform3D.IDENTITY
var _grip := 0.0 # how much the hand follows it


static func length_of(act) -> float:
	return IN + act.seconds() + OUT


## `result`: what the host decided. `lend`: (props, hold) -> the gun, following `hold` until it's called with
## null; or null if there's none to lend.
static func play(session, interaction: Node, item, result: Dictionary, lend: Callable) -> void:
	var s := new()
	s.name = "stage"
	s._interaction = interaction
	s._props = interaction.properties
	s._item = item
	s._act = item.act
	s._act.bus = interaction.properties.shotgun.speaker_live.bus
	session.add_child(s)
	await s._until_playing()
	session.dev.act_snapshots(item.act, s._props)
	if s._act.stage() == s._act.TABLE:
		await s._on_the_table(session, result)
	else:
		await s._in_hands(result, lend)
	s.queue_free()


# --- In somebody's hands ---------------------------------------------------------------------------------------

func _in_hands(result: Dictionary, lend: Callable) -> void:
	var mine: bool = _props.is_active
	var before: String = _props.cam.activeSocket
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
func _light(gun) -> Dictionary:
	for l in LIGHTS:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.light_energy = l[2]
		light.omni_range = 12.0
		light.omni_attenuation = 0.5
		light.light_cull_mask = OURS
		_act.add_child(light)
		tree_exiting.connect(light.queue_free)
	var was := {}
	for m in gun.find_children("*", "VisualInstance3D", true, false) if gun != null else []:
		if not m is Light3D:
			was[m] = m.layers
			m.layers |= OURS
	for m in _act.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= OURS
	return was


func _take_hand() -> void:
	_held = _props.user_item_array_mesh_L[_item.id]
	_hand = _props.hands.hand_parent_L
	_hand_home = _hand.transform
	_to_hand = (_hand.global_transform.affine_inverse() * _held.global_transform).affine_inverse()


func _give_hand_back() -> void:
	_hand.transform = _hand_home
	_props.hands.ResetItemHands()


## The hand carries what the act moves, for as long as there's something to see.
func _process(delta: float) -> void:
	if _held == null:
		return
	var there: bool = _act.prop.visible
	_grip = move_toward(_grip, 1.0 if there else 0.0, delta / 0.2)
	if there:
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


## The game first has the item picked up.
func _until_playing() -> void:
	var first: bool = _props.is_active
	var animator: AnimationPlayer = _interaction.animator_items_firstperson if first else _interaction.animator_items_thirdperson
	var anim: String = (NewItem.FP_ANIM if first else NewItem.TP_ANIM) % _item.id
	var waited := 0.0
	while animator.current_animation != anim and waited < 4.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
