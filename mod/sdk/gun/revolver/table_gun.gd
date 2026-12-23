## The revolver in the middle of the table. Before every load it moves over for the game's tray, opens,
## takes the rounds on it, is spun and snaps shut. What's seen says nothing about where the round ended up: the host's dice have
## that, and the chambers are shown empty from then on.
extends "revolver.gd"

const Poses = preload("../../fx/poses.gd")

const FRAME := "shotgun visible model parent"
## On its side, resting on the cylinder. In the space of the game's gun lying there: +Y is its muzzle and +Z
## its top, but it's on its side too, so -X is away from the table. The grip's to the right of whoever's turn
## it is, for their right hand. held.gd starts from the same place.
const LAID := [Vector3(-0.11, 0, 0), Vector3(-0.03, 1, 0), Vector3(0, 0, -1)]
## Held up for a load, as the game's loading camera sees it: +X right, +Y up, -Z away. The muzzle's over bare table,
## not in front of the tray, or it looks like they touch.
const UP := [Vector3(0.75, -0.82, -3.1), Vector3(-0.6, -0.2, -0.78), Vector3(0.7, 0.6, -0.3)]
## Smaller, and closer by as much: it looks the same from there, and its barrel stays clear of the table and of the
## tray's box (at 0.66 it still ran into the box).
const NEARER := 0.5
const CAMERA := Transform3D(Basis(Vector3(-0.287576, 0.031481, -0.95724), Vector3(-0.773837, 0.581271, 0.251594),
	Vector3(0.564336, 0.813101, -0.142799)), Vector3(2.499, 4.157, -0.488))

## Seconds into a load. The game's tray starts up at 0.7, and its rounds are there to see from about 2.
const LIFT_AT := 0.25
const OPEN_AT := 1.9
const TAKE_AT := 2.5
const TRAY_AT := 0.7
const TRAY_GONE := 1.2 # and down again, once it's been shown
const MOVE := 0.45
const HOP := 0.6
const SPIN := 1.5
const REACH := 0.36
const ON_TRAY := 1.0 # a round's size there

var _table # sdk/table.gd
var _on_tray: Array = [] # our rounds where the game puts its shells
var _main: GeometryInstance3D # the game's own gun: ours fades as it does
var _space := Transform3D.IDENTITY
var _up := 0.0 # 0 lying on the table, 1 held up


func settle(looks) -> bool:
	_main = get_parent()
	var layers := _main.layers # before it's hidden
	_table = looks.session.table
	var im = looks.session.table.intermediary()
	var n: Node = _main
	while n is Node3D and n.name != FRAME:
		_space = n.transform * _space
		n = n.get_parent()
	if not n is Node3D:
		return false
	_space = _space.affine_inverse()
	for m in find_children("*", "MeshInstance3D", true, false):
		m.layers = layers
	hide_the_shotgun(looks)
	_relabel(im.intbranch_shotgun.get_parent(), looks)
	for holder in im.roundManager.shell_loader.shell_instance_array:
		var shell: MeshInstance3D = holder.get_child(0).shell
		looks.hide_mesh(shell)
		_on_tray.append(_round_like(shell, looks, layers))
	sounds.bus = looks.session.table.all_props()[0].shotgun.speaker_live.bus if not looks.session.table.all_props().is_empty() else &"Master"
	return true


## The one in the middle, with the clamps: they only fit that.
static func hide_the_shotgun(looks) -> void:
	var im = looks.session.table.intermediary()
	for m in [im.globalparent_shotgun_main, im.globalparent_shotgun_forestock, im.globalparent_shotgun_window, im.globalparent_shotgun_cut_segment_mesh]:
		looks.hide_mesh(m)
	for arm in im.roundManager.centerpiece.animators_arm:
		for path in _moved_by(arm):
			for m in arm.get_node(arm.root_node).get_node(path).find_children("*", "MeshInstance3D", true, false):
				looks.hide_mesh(m)


## One of our rounds lying where a shell does, brass at the same end.
func _round_like(shell: MeshInstance3D, looks, layers: int) -> MeshInstance3D:
	var ours := MeshInstance3D.new()
	ours.mesh = _meshes.round
	var theirs := shell.mesh.get_aabb()
	var box := ours.mesh.get_aabb()
	var turned := Basis.IDENTITY
	if theirs.get_longest_axis_index() == Vector3.AXIS_Y:
		turned = Basis(Vector3.RIGHT, PI / 2)
	elif theirs.get_longest_axis_index() == Vector3.AXIS_X:
		turned = Basis(Vector3.UP, PI / 2)
	turned = turned.scaled(Vector3.ONE * ON_TRAY)
	ours.transform = Transform3D(turned, theirs.get_center() - turned * box.get_center())
	ours.layers = layers
	ours.visible = false
	shell.add_child(ours)
	looks.forget(ours)
	return ours


## What you point at to pick it up: what it's called, and its reach (it's a third as long as the shotgun and its
## grip's on the other side).
func _relabel(collider: Node3D, looks) -> void:
	for n in collider.get_children():
		if "itemName" in n:
			looks.change(n, "itemName", "REVOLVER")
			looks.change(n, "itemDescription", looks.about)
	var t := collider.transform
	looks.change(collider, "transform", Transform3D(t.basis * Basis.from_scale(Vector3(REACH, 1, 1)) * Basis(Vector3.RIGHT, PI), t.origin + Vector3(-0.3, 0, 0)))


## The nodes an animator moves.
static func _moved_by(player: AnimationPlayer) -> Array:
	var out := {}
	for name in player.get_animation_list():
		var anim := player.get_animation(name)
		for t in anim.get_track_count():
			out[NodePath(String(anim.track_get_path(t).get_concatenated_names()))] = true
	return out.keys()


func load_up(lives: int) -> void:
	for i in _on_tray.size():
		_on_tray[i].visible = i < lives
	_show_and_spin(lives)
	await _wait(LIFT_AT)
	_move(1.0)
	await _wait(TRAY_AT + _table.game_state().MAIN_sequence_visible_duration + TRAY_GONE - LIFT_AT)
	_move(0.0)


func _show_and_spin(lives: int) -> void:
	await _wait(OPEN_AT)
	await swing_out()
	await _wait(TAKE_AT - OPEN_AT - SWING)
	for i in lives:
		_on_tray[lives - 1 - i].visible = false
		await insert(on_top(i * 2))
	await spin(randi_range(14, 21), SPIN)
	await swing_in()
	for i in CHAMBERS:
		put(i, EMPTY)


## From lying to held up: off the table first, as it turns over on the way.
static func between(laid: Transform3D, x: float) -> Transform3D:
	return laid.interpolate_with(held_up(), x).translated(Vector3.UP * HOP * sin(PI * x))


static func held_up() -> Transform3D:
	return CAMERA * Transform3D(Basis.from_scale(Vector3.ONE * NEARER)) * Poses.of([0.0] + UP)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _move(to: float) -> void:
	create_tween().tween_property(self, "_up", to, MOVE).set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	global_transform = between(_main.global_transform * _space * Poses.of([0.0] + LAID), _up)
	for m in _parts.values():
		m.transparency = _main.transparency
