extends "res://tests/test_case.gd"
## For tests of a gamemode played in hands (sdk/gun/hand_mode.gd) between machines: a host at seat 0, a client at 1, and at
## 2 someone whose moves only reach the host. The wire is test_network.gd's, and the game is as much of it as they need.

const Network = preload("res://tests/test_network.gd")

const THIRD := 3 # their steam id


class Cursor:
	extends RefCounted
	var on := false
	func SetCursor(visible: bool, _sound: bool) -> void: on = visible


class Player:
	extends RefCounted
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


class Table:
	extends "res://tests/test_network.gd".Table
	var players := {}
	var game := Game.new()
	func sockets() -> Array: return players.keys()
	func props(socket: int): return players.get(socket)
	func all_props() -> Array: return players.values()
	func intermediary(): return game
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


func key_press(key: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = true
	return e
