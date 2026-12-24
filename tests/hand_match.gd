extends "res://tests/test_case.gd"
## For tests of a gamemode played in hands (sdk/gun/hand_mode.gd) between machines: a host at seat 0, a client at 1, and at
## 2 someone whose moves only reach the host. The wire is test_network.gd's, and the game is as much of it as they need.

const Network = preload("res://tests/test_network.gd")
const NewItem = preload("res://mod/sdk/gun/items/new_item.gd")

const THIRD := 3 # their steam id


class Cursor:
	extends RefCounted
	var on := false
	func SetCursor(visible: bool, _sound: bool) -> void: on = visible


class Permissions:
	extends RefCounted
	var items := false
	var gun := false
	func SetItemPermissions(on: bool) -> void: items = on
	func SetPermission_Shotgun(on: bool) -> void: gun = on
	func SetMainPermission(on: bool) -> void:
		items = on
		gun = on


## Anything else of a player's that only gets told things: what it's been told.
class Listener:
	extends RefCounted
	var heard := []
	func BeginLerp(where: String) -> void: heard.append(where)
	func SetState() -> void: heard.append(true)
	func Disable() -> void: heard.append(false)
	func SetTargetControllerPrompts(on: bool) -> void: heard.append(on)


class Player:
	extends RefCounted
	var is_active := false # yours
	var has_turn := false
	var is_interacting_with_item := false
	var is_stealing_item := false
	var is_on_secondary_interaction := false
	var permissions := Permissions.new()
	var prompts := false
	var bp_turn: Control # the game's buttons for a controller
	var user_inventory_instance_array := []
	var cam := Listener.new()
	var hover_pan := Listener.new()
	var shotgun := Listener.new()
	func SetTurnControllerPrompts(on: bool) -> void: prompts = on
	func SetAdrenalineControllerPrompts(_on: bool) -> void: pass
	var socket_number := 0
	var user_id := 0
	var user_name := "SOMEONE"
	var health_current := 2
	var health_on_round_start := 2
	var cursor := Cursor.new()


class State:
	extends "res://tests/test_network.gd".GameState
	var MAIN_running_win_routine := false
	var MAIN_shotgun_loading_in_progress := false
	var MAIN_active_first_turn_socket := 0
	var MAIN_active_current_turn_socket := -1
	var MAIN_inventory_by_socket := [[], [], []]
	func FreeLookCameraForAllUsers_Enable() -> void: pass


class Centerpiece:
	extends RefCounted
	var faces := -1
	var docked := 0
	func MoveToSocket(socket: int) -> void: faces = socket
	func MoveToLoadingDock() -> void:
		faces = -1
		docked += 1


class Rounds:
	extends RefCounted
	var ended := [] # what the host told it: [from whom, the winner]
	func UserEndTurn_Packet(from_socket: int, passing: bool, empty: bool, winner: int) -> void:
		if passing and empty:
			ended.append([from_socket, winner])
	func GetDirection(me: int, them: int) -> String:
		return ["self", "left", "forward", "right"][posmod(them - me, 4)]


## The game: what the host tells it to do.
class Game:
	extends RefCounted
	var centerpiece := Centerpiece.new()
	var roundManager := Rounds.new()
	var said := []
	func send_p2p_packet(_to: int, _packet: Dictionary) -> void: pass
	func PipeData(packet: Dictionary) -> void: said.append(packet)


## Someone's item, picked up. The game's done with it once it's told so.
class Interaction:
	extends Node
	var properties: Player
	var animator_items_firstperson := AnimationPlayer.new()
	var animator_items_thirdperson := animator_items_firstperson
	var ended := 0
	func _init(p: Player, id: int) -> void:
		properties = p
		add_child(animator_items_firstperson)
		var anim: String = (NewItem.FP_ANIM if p.is_active else NewItem.TP_ANIM) % id
		var library := AnimationLibrary.new()
		library.add_animation(anim, Animation.new())
		animator_items_firstperson.add_animation_library("", library)
		animator_items_firstperson.play(anim)
	func EndItemInteraction(_packet: Dictionary) -> void:
		ended += 1
		properties.is_interacting_with_item = false
		properties.has_turn = true
		properties.permissions.items = properties.is_active
		properties.permissions.gun = properties.is_active


class Table:
	extends "res://tests/test_network.gd".Table
	var players := {}
	var game := Game.new()
	func sockets() -> Array: return players.keys()
	func props(socket: int): return players.get(socket)
	func all_props() -> Array: return players.values()
	func intermediary(): return game
	func next_turn_socket(socket: int, _after := false) -> int: return (socket + 1) % 3
	func packets(): return game


## Both in this gamemode, with nothing sent yet. What they see (cups, screens) is the test's to replace.
func seats_in(mode: String, charges: int, table: GDScript = Table) -> Array:
	var net := Network.new()
	var seats: Array = net.pair([], mode)
	for s in seats:
		var old = s.table
		s.table = table.new()
		s.table.host = old.host
		s.table.gs = State.new()
		for i in 3:
			var p := Player.new()
			p.socket_number = i
			p.user_id = [Network.HOST, Network.CLIENT, THIRD][i]
			p.health_current = charges
			p.health_on_round_start = charges
			p.is_active = i == s.table.local_socket()
			s.table.players[i] = p
	seats[1].change_mode(mode)
	seats[0].mode.enter()
	return seats


## In place of one of the gamemode's own.
func swap(seat, what: String, node: Node) -> void:
	seat.mode.get(what).free()
	seat.mode.set(what, node)
	seat.add_child(node)


func done(seats: Array) -> void:
	for s in seats:
		s._exit_tree()
		s.free()


## They do this, from their own machine.
func from(seats: Array, who: int, move: Dictionary) -> void:
	var host = seats[0].mode
	if who == 2:
		host.asked(2, "move", {"number": host._dealer.number, "move": move})
	else:
		seats[who].ask("move", {"number": seats[who].mode.seen.number, "move": move})


## Whoever's turn it is does.
func play(seats: Array, move: Dictionary) -> void:
	from(seats, seats[0].mode._dealer.turn, move)


## They click on one of theirs, and the host's game says yes: every machine has them pick it up. Returns what each shows it with.
func use(seats: Array, who: int, id: int) -> Array:
	var out := []
	for i in [1, 0]: # what the host answers gets to a client that knows about it
		var p = seats[i].table.players[who]
		var item := Interaction.new(p, id)
		tree().root.add_child(item)
		out.push_front(item)
		p.has_turn = false
		p.is_interacting_with_item = true
		if p.is_active: # the game does that
			p.permissions.items = false
		seats[i].mode.play_item(item, id, {"packet alias": "interact with item", "socket_number": who, "item_id": id})
		seats[i].mode.tick(0.1)
	return out


func key_press(key: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = true
	return e
