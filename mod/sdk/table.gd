## Read-only access to the multiplayer match (mp_main). Everything that knows the game's node
## layout lives here, so a game update means fixing one file.
extends RefCounted

const INTERMEDIARY := "/root/mp_main/standalone managers/interactions/interaction intermediary"

var tree: SceneTree


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


## The game's autoloads, looked up at runtime so this file also opens cleanly in the editor.
func vars() -> Node:
	return tree.root.get_node("GlobalVariables")


func steam() -> Node:
	return tree.root.get_node("GlobalSteam")


func in_match() -> bool:
	return intermediary() != null


## The game's hub: game_state, instance_handler, packets, roundManager, intermed_properties...
func intermediary() -> Node:
	return tree.root.get_node_or_null(INTERMEDIARY)


func game_state() -> Node:
	var i = intermediary()
	return i.game_state if i != null else null


func packets() -> Node:
	var i = intermediary()
	return i.packets if i != null else null


## In the lobby, before a match. Bot matches don't have one.
func players_in_lobby() -> int:
	return steam().LOBBY_MEMBERS.size()


func is_host() -> bool:
	return steam().STEAM_ID == steam().HOST_ID or vars().mp_debugging


## Every player instance's properties (MP_UserInstanceProperties).
func all_props() -> Array:
	var i = intermediary()
	if i == null or i.instance_handler == null:
		return []
	return i.instance_handler.instance_property_array


func props(socket: int) -> Node:
	for p in all_props():
		if p.socket_number == socket:
			return p
	return null


func sockets() -> Array[int]:
	var out: Array[int] = []
	for p in all_props():
		out.append(int(p.socket_number))
	out.sort()
	return out


func name_of(socket: int) -> String:
	var p = props(socket)
	return String(p.user_name) if p != null else "SEAT %d" % socket


func local_socket() -> int:
	var i = intermediary()
	if i == null or i.intermed_properties == null:
		return -1
	return int(i.intermed_properties.socket_number)


## A player's own space: the middle of the table is at 0, they sit at +X, the table top is at y 0.49.
static func seat_of(p) -> Transform3D:
	return p.get_parent().get_parent().global_transform.orthonormalized()


## Moves this player's camera, in their own space. The game's goes to places it has by name, so `place` is one more.
## With fields of view it doesn't know (42, 48, 51.5, 58.5...) the game leaves its defibrillator in the picture.
static func look(p, place: String, pos: Vector3, rot: Vector3, fov: float) -> void:
	var there = null
	for s in p.cam.socketArray:
		if s.socketName == place:
			there = s
	if there == null:
		there = p.cam.socketArray[0].duplicate()
		there.socketName = place
		p.cam.socketArray.append(there)
	there.pos = pos
	there.rot = rot
	there.fov = fov
	p.cam.BeginLerp(place, true)


## Is the game's own menu up (Esc)?
func menu_open() -> bool:
	var i = intermediary()
	return i != null and i.ingame_lobby_ui != null and i.ingame_lobby_ui.viewing_ui


func round_index() -> int:
	var gs = game_state()
	return int(gs.MAIN_active_round_index) if gs != null else 0


## Is there no other after this one?
func is_last_round() -> bool:
	return round_index() == int(vars().debug_round_index_to_end_game_at)


## The last round of a longer match. A one-round match has no final round to build up to:
## Closing Time would just double the whole thing.
func is_final_round() -> bool:
	return round_index() > 0 and is_last_round()


func current_turn_socket() -> int:
	var gs = game_state()
	return int(gs.MAIN_active_current_turn_socket) if gs != null else -1


## Who the turn would pass to next from `socket`, using the current turn order, or (`turned`) the
## other way round, as it'll be once the remote has been used.
func next_turn_socket(socket: int, turned := false) -> int:
	var i = intermediary()
	if i == null or i.roundManager == null:
		return -1
	var gs = game_state()
	var order: String = gs.MAIN_active_turn_order
	if turned:
		gs.MAIN_active_turn_order = "CCW" if order == "CW" else "CW"
	var next := int(i.roundManager.GetNextTurn_Socket(socket))
	gs.MAIN_active_turn_order = order
	return next


## The announced (public) shells of the current load: [lives, blanks].
func visible_counts() -> Array[int]:
	var gs = game_state()
	var lives := 0
	var blanks := 0
	if gs != null and gs.MAIN_active_sequence_dict is Dictionary and gs.MAIN_active_sequence_dict.has("sequence_visible"):
		for s in gs.MAIN_active_sequence_dict.sequence_visible:
			if s == "live":
				lives += 1
			else:
				blanks += 1
	return [lives, blanks]
