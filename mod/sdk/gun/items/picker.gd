## Pick one of the other players, for an item: the way the game has you pick who to shoot, with the mouse or a
## controller. The click comes in through its own code for that (sdk/hooks/shotgun_interaction.gd). The host may not
## take the answer, so this stays open until whoever opened it closes it.
extends Node

const CAMERA := "select opponent" # the game's own
const HINT := 30.0 # seconds, unless you've picked by then

var props    # MP_UserInstanceProperties, yours
var _session # sdk/session.gd
var _hint := ""


## `among`: only these, if there are any.
static func open(session, p, hint: String, among := []) -> Node:
	var it := new()
	it.name = "picker"
	it.props = p
	it._session = session
	session.add_child(it)
	p.cam.BeginLerp(CAMERA)
	for other in session.table.all_props():
		if other != p and (among.is_empty() or int(other.socket_number) in among):
			other.hover_pan.SetState() # only if they're alive
	it._show(true)
	session.mode.picker = it
	if hint != "":
		it._hint = hint
		session.hud.show_note(hint, HINT)
	return it


func choose(socket: int) -> void:
	_session.ask("pick", {"who": socket})


func close() -> void:
	if is_instance_valid(props):
		for other in _session.table.all_props():
			other.hover_pan.Disable()
		_show(false)
	_session.mode.picker = null
	_session.hud.drop_note(_hint)
	queue_free()


func _show(on: bool) -> void:
	_session.table.vars().cursor_state_after_toggle = on
	props.cursor.SetCursor(on, on)
	props.shotgun.SetTargetControllerPrompts(on)
