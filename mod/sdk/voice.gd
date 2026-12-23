## What players say, in the box the dealer talks in when you play alone: typed out letter by letter, with his clicks. Every
## seat has a pitch of its own.
extends Node

const PITCH := [0.5, 0.64, 0.42, 0.78] # by seat. His is 0.5 to 0.6
const WOBBLE := 0.05
const HUSH := 0.05    # the last one has to stop typing before the next can start

var session           # session.gd
var lift := 0.0       # pixels: higher than the game has it, for what's below
var _said := 0
var _homes := {}      # node -> where the game has it


## Says it, and it's there for this long, or until the next one. Returns when it's gone.
func say(socket: int, text: String, seconds: float) -> void:
	var box = _box()
	if box == null:
		return
	_said += 1
	var now := _said
	box.HideText()
	await _wait(HUSH)
	if now != _said:
		return
	var pitch: float = PITCH[posmod(socket, PITCH.size())]
	box.rand_pitch_0 = pitch
	box.rand_pitch_1 = pitch + WOBBLE
	_lift(box, lift)
	box.ShowText_Forever(text)
	session.dev.debug_snapshots("says", [0.7])
	await _wait(seconds - HUSH)
	if now == _said and is_instance_valid(box):
		_put_away(box)


func hush() -> void:
	_said += 1
	var box = _box()
	if box != null:
		_put_away(box)


func _put_away(box) -> void:
	box.HideText()
	_lift(box, 0.0) # the game talks in it too


## The text and what's behind it, not the node they're in: the game shakes that one every frame.
func _lift(box, by: float) -> void:
	for node in [box.dialogueUI, box.dialogueUI_backdrop]:
		if not _homes.has(node):
			_homes[node] = node.position
		node.position = _homes[node] - Vector2(0, by)


## The game's (MP_Dialogue), or null if there's none.
func _box():
	var p = session.table.props(session.table.local_socket())
	return p.get("dialogue") if p != null else null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
