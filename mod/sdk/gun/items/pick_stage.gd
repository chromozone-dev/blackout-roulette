## Puts on the act of an item that's for another player (`picks` in its spec), and keeps the game waiting until that's
## been picked: sdk/gun/items/picker.gd for you, while everyone else sees it in the hands of whoever is picking. Then
## it goes across the table, in front of everybody.
##
## Its act has three moves more than others: offer() (up, and there it stays), place(where) and withdraw() (if there's nobody
## left to give it to).
extends "stage.gd"

const Picker = preload("picker.gd")

const NOBODY := -1
## The camera, from your own side: all four places at once.
const ACROSS := "blackout stage across"
const ACROSS_FOV := 51.5
const ACROSS_FROM := Vector3(9.8, 6.5, 0.0)
const ACROSS_TURN := Vector3(-38.0, 90.0, 0.0)
const TURN_TIME := 0.25 # the camera's off before it is
const LIGHT := 0.8      # there's no gun with it: nothing dark
const SEEN := 0.7       # it stays on it for a moment

var _follows := false # in your own hands: it goes where the camera goes
var _picker = null


## `who`: () -> the socket it's for, or -1 as long as nobody knows; the mode's picking() says whether we're still waiting.
## `place`: (socket) -> where it ends up, in the world. `landed`: (socket), as it gets there.
static func play_for(session, interaction: Node, item, packet: Dictionary, who: Callable, place: Callable, landed: Callable) -> void:
	var s := new()
	s._set_up(session, interaction, item)
	await s._until_playing()
	session.dev.act_snapshots(item.act, s._props)
	await s._pick(session, who, place, landed)
	if is_instance_valid(interaction): # the game leaves this to the item, if it's one that asks for more
		interaction.EndItemInteraction(packet)
	s.queue_free()


func _pick(session, who: Callable, place: Callable, landed: Callable) -> void:
	var user := int(_props.socket_number)
	var mine: bool = _props.is_active
	var me = session.table.props(session.table.local_socket())
	_act.theirs = not mine
	_follows = mine
	process_priority = 100 # after the camera
	if mine:
		_follow()
	else:
		_act.global_transform = Table.seat_of(_props) * Transform3D(FACING, THEIRS)
		_take_hand()
	_paint(_layers())
	if mine:
		_light(null, LIGHT)
	await _act.offer()
	if mine and session.mode.picking() == user:
		_picker = Picker.open(session, _props, String(_item.spec.picks))
	while session.mode.picking() == user and is_instance_valid(_props):
		await get_tree().process_frame
	if is_instance_valid(_picker):
		_picker.close()
	var on: int = who.call()
	_follows = false
	if on == NOBODY or not is_instance_valid(_props) or session.table.props(on) == null:
		_act.withdraw()
		await _wait(OUT)
	else:
		var before: String = me.cam.activeSocket if me != null and not mine else "home"
		if me != null:
			Table.look(me, ACROSS, ACROSS_FROM, ACROSS_TURN, ACROSS_FOV)
		await _wait(TURN_TIME)
		_carried = false
		session.dev.debug_snapshots("%s_goes_%s" % [_act.name, "fp" if mine else "tp"], [0.15, 0.35, 0.7, 1.1])
		await _act.place(place.call(on))
		landed.call(on)
		_act.prop.hide()
		await _wait(SEEN)
		if me != null and is_instance_valid(me):
			me.cam.BeginLerp(before, true)
	if _held != null and is_instance_valid(_props):
		_give_hand_back()


func _process(delta: float) -> void:
	if _follows and is_instance_valid(_props):
		_follow()
	super(delta)


## Whatever its field of view: the same place in the picture.
func _follow() -> void:
	var cam: Camera3D = _props.cam.cam
	var away := HEIGHT / 2.0 / tan(deg_to_rad(cam.fov) / 2.0)
	_act.global_transform = cam.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -away))
