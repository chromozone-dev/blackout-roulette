## What there is to see of a game played in hands (hand_mode.gd): one thing after the other, each when the one before is
## done, and where your camera goes with it.
extends Node3D

const Table = preload("../table.gd")

var session # sdk/session.gd
var looks   # the revolver's (sdk/gun/revolver/looks.gd)
var _watched := -1 # whose turn your camera is on
var _queue: Array[Callable] = []
var _busy := false


## Something else to do, when it's come to that. It can await.
func then(what: Callable) -> void:
	_queue.append(what)
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		await _queue.pop_front().call()
	_busy = false


func busy() -> bool:
	return _busy


## Whose turn it is: look at them.
func turn_to(socket: int) -> void:
	then(_look_at.bind(socket))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _me():
	return session.table.props(session.table.local_socket())


## `place`: [its name, position, rotation, field of view], in your own space (table.gd's look()).
func _camera(place: Array) -> void:
	var p = _me()
	if p != null:
		Table.look(p, place[0], place[1], place[2], place[3])


func _look_at(socket: int) -> void:
	_watched = socket
	var p = _me()
	if p == null:
		return
	var towards: String = session.table.intermediary().roundManager.GetDirection(int(p.socket_number), socket)
	p.cam.BeginLerp("home" if towards in ["self", ""] else "opponent " + towards, true)


## What light falls on the gun on the table, for what lies next to it.
func _table_light() -> int:
	return looks.layers_of(session.table.intermediary().globalparent_shotgun_main)
