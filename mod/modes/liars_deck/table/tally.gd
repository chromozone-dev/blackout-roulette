## How often everyone's gun has clicked since it was loaded: "2/6", nothing before the first, and after 5/6 there's only the
## live left. The others' are over their heads, on the game's own name tags, and yours is on the table next to your gun.
extends Node3D

const Table = preload("../../../sdk/table.gd")
const Guns = preload("../rules/guns.gd")

const WORST := Color(1.0, 0.45, 0.36)         # the game takes most of the red out, and a real one goes dark
const PRINTED := Color(0.86, 0.8, 0.66)       # like what's on the table already
const OVER_NAME := Vector3(0, 0.27, 0)        # on the name tag, in its own scale
const SMALLER := 0.8
const BY_MY_GUN := Vector3(7.95, 0.03, -5.95)  # in your own space (sdk/table.gd's seat_of()), right of its grip
const ON_TABLE := 2.1

var session # sdk/session.gd
var _labels := {} # socket -> Label3D


static func color_of(clicks: int, from := Color.WHITE) -> Color:
	return from.lerp(WORST, clampf((clicks - 1.0) / (Guns.CHAMBERS - 2.0), 0.0, 1.0))


func put(socket: int, clicks: int) -> void:
	var label := _label(socket)
	if label == null:
		return
	label.text = Guns.count(clicks)
	label.modulate = color_of(clicks, PRINTED if socket == session.table.local_socket() else Color.WHITE)


func clear() -> void:
	for label in _labels.values():
		if is_instance_valid(label):
			label.text = ""


func _exit_tree() -> void:
	for label in _labels.values():
		if is_instance_valid(label):
			label.queue_free()


## A copy of the game's name tag, so it looks like one. On it, so it comes and goes with it.
func _label(socket: int) -> Label3D:
	if is_instance_valid(_labels.get(socket)):
		return _labels[socket]
	var p = session.table.props(socket)
	var tag := _tag_of(p)
	var mine: bool = socket == session.table.local_socket()
	if mine: # you have none: like anybody's
		for each in session.table.all_props():
			tag = _tag_of(each) if tag == null else tag
	if p == null or tag == null:
		return null
	var label: Label3D = tag.duplicate(0)
	label.text = ""
	label.show()
	_labels[socket] = label
	if mine:
		add_child(label)
		label.global_transform = Table.seat_of(p) * Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * ON_TABLE), BY_MY_GUN)
		label.outline_size = 0
	else:
		tag.add_child(label)
		label.transform = Transform3D(Basis.from_scale(Vector3.ONE * SMALLER), OVER_NAME)
	return label


func _tag_of(p) -> Label3D:
	if p == null or p.is_active or p.death.nametag == null:
		return null
	for tag in [p.death.nametag] + p.death.nametag.find_children("*", "Label3D", true, false):
		if tag is Label3D and not tag in _labels.values():
			return tag
	return null
