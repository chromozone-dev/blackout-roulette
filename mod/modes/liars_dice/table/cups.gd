## Everyone's cup on the table, and what your camera does while they're shaken, looked under and lifted. It shows
## round.gd's events (../rules/round.gd) one after the other, each when the one before is done.
extends Node3D

signal counted(found: int) # one more die that counts for the bid
signal shown               # they're all up, and everyone's had a look

const Table = preload("../../../sdk/table.gd")
const Bids = preload("../rules/bids.gd")
const Cup = preload("cup.gd")
const Hands = preload("hands.gd")

## In a player's own space (sdk/table.gd's seat_of()): the flat ring between the plate and the tray. The gun turns inside
## of it: a cup is 3.3 from the middle, dice and a cup lying down 3.5, and the revolver reaches 2.5 (the shotgun 7).
const PLACE := Vector3(4.35, 0.49, 0.0)
const SIZE := 0.92
const OWNER := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)) # a cup's owner is at its +Z

const CAMERA_LOOK := ["blackout own dice", Vector3(9.8, 5.2, 0.0), Vector3(-36.0, 90.0, 0.0), 42.0]
const CAMERA_ALL := ["blackout all dice", Vector3(7.95, 13.5, 0.0), Vector3(-60.0, 90.0, 0.0), 42.0]

## Seconds.
const SHAKE := 1.4
const LOOK := 2.6     # under your own cup
const OVER := 0.8     # to get above the table
const LIFT := 0.62    # until you see what's under one
const COUNT := 0.2    # a die that counts
const NEXT := 0.45
const VERDICT := 2.0

var session # sdk/session.gd
var looks # the revolver's (sdk/gun/revolver/looks.gd)
var _cups := {}  # socket -> Cup
var _hands := {} # socket -> Hands, for everyone but you
var _peeking := {} # who's looking under theirs
var _watched := -1 # whose turn your camera is on
var _queue: Array[Callable] = []
var _busy := false


## How long everyone looks at the dice after this call, until the last one's been counted and it has sunk in. The
## host waits this long before the loser pays.
static func seconds_of(call: Dictionary) -> float:
	return OVER + call.cups.size() * (LIFT + NEXT) + int(call.found) * COUNT + VERDICT


## Around the table from whoever called, and the bidder last.
static func order(call: Dictionary) -> Array:
	var seats: Array = call.cups.keys()
	seats.sort()
	var from := seats.find(call.caller)
	var out := seats.slice(from) + seats.slice(0, from)
	out.erase(call.bidder)
	return out + [call.bidder]


# --- The hand, step by step ----------------------------------------------------------------------------------

## Everyone shakes, and you look at yours. `lies`: how the dice lie, the same everywhere (cup.gd's put()).
func hand(event: Dictionary, mine: Array, lies: int) -> void:
	_do(_hand.bind(event, mine, lies))


func call_out(event: Dictionary) -> void:
	_do(_call_out.bind(event))


## Whose turn it is: look at them.
func turn_to(socket: int) -> void:
	_do(_look_at.bind(socket))


## Something else to do, when it's come to that.
func then(what: Callable) -> void:
	_do(what)


func busy() -> bool:
	return _busy


## They've left.
func remove(socket: int) -> void:
	if _cups.has(socket):
		_cups[socket].queue_free()
		_cups.erase(socket)
		_hands.erase(socket)
		_peeking.erase(socket)


## They have another look at their dice, or they've seen enough. It doesn't wait for anything else: while the cups are
## being shaken it shows once they're down.
func peek(socket: int, on: bool) -> void:
	if _peeking.get(socket, false) == on:
		return
	_peeking[socket] = on
	if _cups.has(socket) and _cups[socket].is_down():
		_hold(socket, 1 if on else 0)
		if on:
			_cups[socket].peek()
		else:
			_cups[socket].lower()
	if socket == session.table.local_socket() and not _busy:
		if on:
			_camera(CAMERA_LOOK)
		else:
			_look_at(_watched)


func is_peeking(socket: int) -> bool:
	return _peeking.get(socket, false)


func _do(what: Callable) -> void:
	_queue.append(what)
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		await _queue.pop_front().call()
	_busy = false


func _hand(event: Dictionary, mine: Array, lies: int) -> void:
	_peeking.clear()
	for s in _cups:
		_cups[s].visible = event.dice.has(s)
	_look_at(session.table.local_socket())
	session.dev.debug_snapshots("dice_hand", [0.8, 1.6, 2.1, 2.6, 3.6, 4.6])
	var me: int = session.table.local_socket()
	for s in event.dice:
		var cup := _cup(s)
		if cup != null:
			_shake(s, cup, mine if s == me else _unknown(event.dice[s]), lies + int(s))
	await _wait(SHAKE + 1.0)
	if mine.is_empty():
		await _wait(LOOK)
		return
	_camera(CAMERA_LOOK)
	await _wait(LOOK)


## Everyone lifts their own a little and looks.
func _shake(socket: int, cup: Cup, values: Array, lies: int) -> void:
	if cup.dice.is_empty():
		cup.put(_unknown(values.size()), lies) # something to rattle
	_hold(socket, 2)
	await cup.shake(SHAKE + randf_range(-0.3, 0.1))
	cup.put(values, lies) # they're only picked once the old ones are in the cup
	_hold(socket, 1)
	await cup.slam()
	await _wait(randf_range(0.25, 0.4))
	await cup.peek()
	await _wait(LOOK - 1.2)
	if is_peeking(socket): # they aren't done yet
		return
	await cup.lower()
	if not is_peeking(socket):
		_hold(socket, 0)


func _call_out(event: Dictionary) -> void:
	if _cups.has(event.caller): # a hand flat on the table
		_cups[event.caller].sounds.play(_cups[event.caller], "thump", 4.0)
	_peeking.clear()
	for s in _cups:
		_cups[s].lower()
		_hold(s, 0)
	_camera(CAMERA_ALL)
	session.dev.debug_snapshots("dice_call", [0.7, 1.4, 2.6, 4.0, seconds_of(event) - 0.8])
	await _wait(OVER)
	var found := 0
	for s in order(event):
		var cup := _cup(s)
		if cup != null:
			cup.put(event.cups[s])
			_reveal(s, cup)
		await _wait(LIFT)
		for i in event.cups[s].size():
			if event.cups[s][i] in [event.face, Bids.ONES]:
				found += 1
				if cup != null:
					cup.point_out(i)
				counted.emit(found)
				await _wait(COUNT)
		await _wait(NEXT)
	shown.emit()
	await _wait(VERDICT)


func _reveal(socket: int, cup: Cup) -> void:
	_hold(socket, 1)
	await cup.reveal()
	_hold(socket, 0)


## How many of their hands are on it.
func _hold(socket: int, hands: int) -> void:
	if _hands.has(socket):
		_hands[socket].on_cup = hands


static func _unknown(count: int) -> Array:
	var out := []
	out.resize(count)
	out.fill(0)
	return out


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# --- Where things are ------------------------------------------------------------------------------------------

func _cup(socket: int) -> Cup:
	if _cups.has(socket):
		return _cups[socket]
	var p = session.table.props(socket)
	if p == null:
		return null
	var cup := Cup.new()
	add_child(cup)
	if not cup.build(session.base_dir):
		session.log_line("the dice cup's model couldn't be loaded")
	cup.sounds.bus = p.shotgun.speaker_live.bus
	cup.global_transform = Table.seat_of(p) * Transform3D(OWNER.scaled(Vector3.ONE * SIZE), PLACE)
	_paint(cup)
	_cups[socket] = cup
	if not p.is_active:
		var hands := Hands.new()
		cup.add_child(hands)
		if hands.setup(p, cup):
			_hands[socket] = hands
	return cup


## Lit like the gun on the table.
func _paint(cup: Cup) -> void:
	cup.layers = looks.layers_of(session.table.intermediary().globalparent_shotgun_main)


func _camera(place: Array) -> void:
	var p = session.table.props(session.table.local_socket())
	if p != null:
		Table.look(p, place[0], place[1], place[2], place[3])


func _look_at(socket: int) -> void:
	_watched = socket
	var p = session.table.props(session.table.local_socket())
	if p == null or is_peeking(int(p.socket_number)): # that's where you are until you let go
		return
	var towards: String = session.table.intermediary().roundManager.GetDirection(int(p.socket_number), socket)
	p.cam.BeginLerp("home" if towards in ["self", ""] else "opponent " + towards, true)
