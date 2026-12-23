## A toe tag in front of whoever has the gun next, so nobody forgets: on their side of the table, the right way up for them. It's there
## until the gun is, and then it goes over the edge.
extends Node3D

const Table = preload("../../../sdk/table.gd")
const Stage = preload("../../../sdk/gun/items/stage.gd")
const ToeTag = preload("toe_tag.gd")

## In front of a player (stage.gd's FACING): to the right, or a penny would come down on it.
const WHERE := Vector3(4.35, 0.5, -1.5)
const TURNED := -0.14
const SIZE := 1.15
const OFF := Vector3(2.4, -1.2, 0.0) # over the edge, towards them
const TIME := 0.5

var _act # toe_tag.gd


static func place(props) -> Transform3D:
	return Table.seat_of(props) * Transform3D(Stage.FACING * Basis(Vector3.UP, TURNED) * ToeTag.lying() * Basis().scaled(Vector3.ONE * SIZE), WHERE)


## `item`: the toe tag's act_item.gd.
static func leave(session, item, props) -> Node3D:
	var it := new()
	it.name = "toe tag"
	it._act = item.act
	session.add_child(it)
	it.global_transform = place(props)
	for name in ["tag", "loop"]:
		it._act.add(it, name).layers = props.user_item_array_mesh_L[item.id].layers
	return it


## It has done its work.
func go() -> void:
	_act.sound("gone")
	var out := Vector3(global_position.x, 0, global_position.z).normalized()
	var tw := create_tween()
	var from := global_position
	tw.tween_method(func(t: float): global_position = from + out * OFF.x * t + Vector3(0, OFF.y * maxf(0.0, t - 0.6) / 0.4, 0), 0.0, 1.0, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
