## Somebody's own revolver (looks.gd's each_their_own). It lies by their right hand until they take it, and then it's
## pointed at anyone at the table, themselves included. Nothing of the game's moves it: each of these is for the gamemode to
## call, and starts from wherever it is.
extends "held.gd"

const Table = preload("../../table.gd")
const Heads = preload("../../heads.gd")

## On its side on the felt, muzzle away from them.
const HOME := [Vector3(8.6, 0.38, -3.2), Vector3(-1, 0.03, 0.3), Vector3(0.3, 0, 1)]
## Held where you can see what's in it.
const FP_LOAD := [Vector3(8.5, 6.2, -0.2), Vector3(-0.5, 0.3, 0.8), Vector3(0.5, 0.85, 0.1)]
const TP_LOAD := [Vector3(11.2, 4.6, -0.9), Vector3(-0.75, 0.45, 0.5), Vector3(0.4, 0.9, 0)]

const EYES := Vector3(14.19, 8.56, 0.0) # the first person camera
## From the eyes: towards who it's for, to the right, and down.
const FP_ARM := Vector3(3.1, 0.75, 1.05)
const TP_ARM := Vector3(3.4, 1.3, 0.8)

## Seconds.
const TAKE := 0.6
const POINT := 0.5
const BACK := 0.55
const LOAD := 3.0
const FALL_TAKES := 0.6

var _looks
var _in_hand := false
var _up := 0.0        # 0 lying on the table, 1 in their hands, which sway a little
var _hand_light := 1  # what falls on it there


func settle(looks, props) -> bool:
	if not super(looks, props):
		return false
	_looks = looks
	for m in find_children("*", "MeshInstance3D", true, false):
		_hand_light = m.layers
	_keys = [[0.0] + HOME]
	props.shotgun.SetShotgunVisible_Local(true)
	if not props.is_active:
		_hand.visible = false
	_be_lit()
	return true


func take() -> void:
	_pick_up(TP_HOLD if not _props.is_active else FP_HOLD)


func _pick_up(to: Array) -> void:
	show()
	_go(to, TAKE)
	if _in_hand:
		return
	_in_hand = true
	_be_lit()
	_take_in_hand(true)
	sounds.play(self, "pick")


func point_at_self() -> void:
	_go(FP_AIM if _props.is_active else TP_AIM, POINT)


## `head`: where theirs is, in the world.
func point_at(head: Vector3) -> void:
	_go(aimed(Table.seat_of(_props).affine_inverse() * head, _props.is_active), POINT)


## In the shooter's own space: at arm's length, and right at them.
static func aimed(head: Vector3, first_person: bool) -> Array:
	var arm := FP_ARM if first_person else TP_ARM
	var eyes := EYES if first_person else Heads.HEAD
	var ahead := head - eyes
	ahead.y = 0.0
	ahead = ahead.normalized()
	var from := eyes + ahead * arm.x + ahead.cross(Vector3.UP) * arm.y + Vector3.DOWN * arm.z
	return [from, (head - from).normalized(), Vector3.UP]


## It goes off, or doesn't. In someone else's hands it drops if they've just shot themselves.
func fire(live: bool, themselves: bool) -> void:
	put(on_top(), LIVE if live else EMPTY)
	await pull()
	put(on_top(), EMPTY) # nobody gets to count what's left
	if live:
		_kick = 1.0
		if themselves:
			fall()


## They're hit.
func fall() -> void:
	if not _in_hand:
		return
	if not _props.is_active:
		_go(TP_FALLEN, 0.4)
	await get_tree().create_timer(FALL_TAKES, false).timeout # you see nothing by then
	lie_low()


func put_back() -> void:
	if not _in_hand:
		return
	_go(HOME, BACK)
	_in_hand = false
	await get_tree().create_timer(BACK * 0.75, false).timeout
	if _in_hand or not is_inside_tree():
		return
	sounds.play(self, "pick", -4.0, 0.85)
	_take_in_hand(false)
	_be_lit()


## It's back where it was, whatever happened to them.
func rest() -> void:
	lie_low()
	show()


## They're out: it's gone with them.
func lie_low() -> void:
	if _in_hand:
		_take_in_hand(false)
	_in_hand = false
	_keys = [[0.0] + HOME]
	_be_lit()
	hide()


## Up, open, one in, spun, shut, and down again. Where it ended up nobody knows but the host.
func load_one() -> void:
	lie_low()
	_pick_up(FP_LOAD if _props.is_active else TP_LOAD)
	await get_tree().create_timer(TAKE, false).timeout
	await swing_out()
	await insert(on_top(2))
	await spin(randi_range(9, 14), 1.0)
	await swing_in()
	for i in CHAMBERS:
		put(i, EMPTY)
	await put_back()


func _go(to: Array, seconds: float) -> void:
	var now := Poses.at(_keys, _t)
	_keys = [[0.0, now.origin, -now.basis.z, now.basis.y], [seconds] + to]
	_t = 0.0


## Like what lies next to it, or like what's in their hands.
func _be_lit() -> void:
	var by: int = _hand_light if _in_hand else _looks.layers_of(_looks.session.table.intermediary().globalparent_shotgun_main)
	for m in find_children("*", "MeshInstance3D", true, false):
		m.layers = by


func _process(delta: float) -> void:
	_t += delta
	_up = move_toward(_up, 1.0 if _in_hand else 0.0, delta / BACK)
	var pose := Poses.at(_keys, _t)
	global_transform = (Table.seat_of(_props) * pose).interpolate_with(get_parent().global_transform * pose, _up)
	_recoil(delta)
	_carry_hand()
