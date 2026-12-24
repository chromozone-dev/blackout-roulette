## Everyone's cup on the table, and what your camera does while they're shaken, looked under and lifted. It shows
## round.gd's events (../rules/round.gd) one after the other, each when the one before is done.
extends "../../../sdk/gun/tabletop.gd"

signal counted(found: int) # one more die that counts for the bid
signal shown               # they're all up, and everyone's had a look

const Bids = preload("../rules/bids.gd")
const Cup = preload("cup.gd")
const Hands = preload("hands.gd")
const Things = preload("things.gd")

## In a player's own space (sdk/table.gd's seat_of()): the flat ring between the plate and the tray. The gun turns inside
## of it: a cup is 3.3 from the middle, dice and a cup lying down 3.5, and the revolver reaches 2.5 (the shotgun 7).
const PLACE := Vector3(4.35, 0.49, 0.0)
const SIZE := 0.92
const OWNER := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)) # a cup's owner is at its +Z

const CAMERA_LOOK := ["blackout own dice", Vector3(9.8, 5.2, 0.0), Vector3(-36.0, 90.0, 0.0), 42.0]
const CAMERA_ALL := ["blackout all dice", Vector3(7.95, 13.5, 0.0), Vector3(-60.0, 90.0, 0.0), 42.0]
const SEAT := Vector3(10.0, 0.49, 0.0) # where whoever it is sits
## What you see of someone else's item: that cup from your side of the table, but closer. If it's held against the far side,
## from further around.
const WATCH_FROM := Vector2(7.4, 4.9) # how far off and how high
const WATCH_AT := 1.25
const AROUND := deg_to_rad(48)
const CAMERA_ITEM := "blackout item %d" # wherever the act wants it. Two, or the game thinks it's there already

## Seconds.
const SHAKE := 1.4
const LOOK := 2.6     # under your own cup
const CALLED := 1.1   # to hear them say it
const OVER := 0.8     # to get above the table
const LIFT := 0.62    # until you see what's under one
const COUNT := 0.2    # a die that counts
const NEXT := 0.45
const VERDICT := 2.0

var _cups := {}  # socket -> Cup
var _hands := {} # socket -> Hands, for everyone but you
var _peeking := {} # who's looking under theirs
var _things: Things # what's in front of everyone
var _using := {}   # the item being used: {act, cup, whose: whose cup, by, over, gone: its owner has left}
var _lies := 0     # how the dice lie in this hand, and after they've been shaken again
var _uses := 0
var _shots := 0


## How long everyone looks at the dice after this call, until the last one's been counted and it has sunk in. The
## host waits this long before the loser pays.
static func seconds_of(call: Dictionary) -> float:
	return CALLED + OVER + call.cups.size() * (LIFT + NEXT) + int(call.found) * COUNT + VERDICT


## Around the table from whoever called, and the bidder last.
static func order(call: Dictionary) -> Array:
	var seats: Array = call.cups.keys()
	seats.sort()
	var from := seats.find(call.caller)
	var out := seats.slice(from) + seats.slice(0, from)
	out.erase(call.bidder)
	return out + [call.bidder]


# --- The hand, step by step ----------------------------------------------------------------------------------

## Everyone shakes, and you look at yours. `lies`: how the dice lie, the same everywhere (cup.gd's put()). `items`: what
## everyone has now, `given`: which of those are new.
func hand(event: Dictionary, mine: Array, lies: int, items := {}, given := {}) -> void:
	then(_hand.bind(event, mine, lies, items, given))


## Someone uses an item. `knows`: what only this machine may show of it, {} if it's nothing (the act's result).
func use(event: Dictionary, knows: Dictionary) -> void:
	then(_use.bind(event, knows))


func call_out(event: Dictionary) -> void:
	then(_call_out.bind(event))


## They've left.
func remove(socket: int) -> void:
	if _things != null:
		_things.clear(socket)
	if _cups.has(socket):
		_cups[socket].hide()
		if _using.get("whose", -1) == socket: # not while something's going on at it
			_using.gone = true
			_using.act.hide()
		else:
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
	if _cups.has(socket) and _cups[socket].is_down() and _using.get("whose", -1) != socket:
		_hold(socket, 1 if on else 0)
		if on:
			_cups[socket].peek()
		else:
			_cups[socket].lower()
	if socket == session.table.local_socket() and (not _busy or _using.get("by", socket) != socket):
		if on:
			_camera(CAMERA_LOOK)
		else:
			_look_at(_watched)


func is_peeking(socket: int) -> bool:
	return _peeking.get(socket, false)


## Where one of yours is on your screen, to pick it. Empty while you're looking elsewhere.
func my_thing(key: String) -> Rect2:
	var me: int = session.table.local_socket()
	return _things.on_screen(me, key, get_viewport().get_camera_3d()) if _things != null and _watched == me and not is_peeking(me) else Rect2()


func _hand(event: Dictionary, mine: Array, lies: int, items: Dictionary, given: Dictionary) -> void:
	_peeking.clear()
	_lies = lies
	for s in _cups:
		_cups[s].visible = event.dice.has(s)
	_look_at(session.table.local_socket())
	session.dev.debug_snapshots("dice_hand", [0.8, 1.6, 2.1, 2.6, 3.6, 4.6])
	if _things != null:
		_things.layers = _table_light()
		_things.tidy()
		_things.keep(items)
		await _things.hand_out(given)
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


## At the cup it's for. You look at whose that is, and if you're the one using it your camera goes with it.
func _use(event: Dictionary, knows: Dictionary) -> void:
	var cup: Cup = _cups.get(event.target)
	var user = session.table.props(event.player)
	var act = _things.act_of(event.item) if _things != null and cup != null and user != null else null
	if _things != null:
		_things.take(event.player, event.item)
	if act == null:
		return
	var mine: bool = event.player == session.table.local_socket()
	_using = {"act": act, "cup": cup, "whose": event.target, "by": event.player, "over": false, "gone": false}
	_watched = event.target
	if not mine:
		_watch(cup, Table.seat_of(user) * SEAT)
	session.dev.debug_snapshots("dice_item_%s_%s" % [event.item, "mine" if mine else "theirs"], act.moments())
	if cup.peeked > 0.0:
		_hold(event.target, 0)
		await cup.lower()
		if _using.gone:
			cup.queue_free()
			_things.scrap(act)
			_using = {}
			return
	act.cup = cup
	act.show()
	act.global_transform = cup.global_transform
	act.from = act.global_transform.affine_inverse() * Table.seat_of(user) * SEAT
	act.bus = user.shotgun.speaker_live.bus
	if act.look.get_connections().is_empty():
		act.look.connect(_go_with.bind(act))
		act.looked.connect(_done_looking.bind(act))
		act.grabbed.connect(_grab.bind(act))
	if _hands.has(event.player):
		_hands[event.player].hold(event.item, act)
	_uses += 1
	_play(act, {"mine": mine, "value": knows.get("saw", {}).get("value", 0), "dice": knows.get("mine", []), "seed": _lies + 1000 * _uses})
	while not _using.over and not _using.gone:
		await get_tree().process_frame
	_using = {}
	if is_peeking(event.target) and _cups.has(event.target): # they've been holding the key all the while
		_hold(event.target, 1)
		cup.peek()


func _play(act, result: Dictionary) -> void:
	var now := _using
	await act.use(result)
	now.over = true
	if now.gone:
		now.cup.queue_free()
		_things.scrap(act)


func _done_looking(act) -> void:
	if _using.get("act") == act:
		_look_at(session.table.local_socket())


func _grab(hands: int, act) -> void:
	if _using.get("act") == act:
		_hold(_using.by, hands)


## `them`: where whoever does it sits.
func _watch(cup: Cup, them: Vector3) -> void:
	var p = _me()
	if p == null or is_peeking(session.table.local_socket()):
		return
	var mine := Table.seat_of(p).affine_inverse()
	var at := mine * cup.global_position
	var out := Vector2(SEAT.x - at.x, SEAT.z - at.z)
	var theirs := mine * them
	var apart := out.angle_to(Vector2(theirs.x - at.x, theirs.z - at.z))
	var from := out.normalized() * minf(WATCH_FROM.x, out.length())
	if absf(apart) > PI * 0.6:
		from = from.rotated(-AROUND) # to their left: from there you see what's in their right hand, not the back of it
	_shoot_from(Vector3(at.x + from.x, at.y + WATCH_FROM.y, at.z + from.y), at + Vector3(0, WATCH_AT, 0), CAMERA_LOOK[3])


## Your camera, where the act wants it.
func _go_with(eye: Vector3, at: Vector3, fov: float, act) -> void:
	var p = _me()
	if p == null or _using.get("act") != act:
		return
	var stage: Transform3D = Table.seat_of(p).affine_inverse() * act.global_transform * act.side()
	_shoot_from(stage * eye, stage * at, fov)


## In your own space.
func _shoot_from(eye: Vector3, at: Vector3, fov: float) -> void:
	var there := Transform3D(Basis.IDENTITY, eye).looking_at(at)
	var turned := there.basis.get_euler() * 180.0 / PI
	turned.y = 90.0 + wrapf(turned.y - 90.0, -180.0, 180.0) # the short way around: you face -X
	_shots += 1
	_camera([CAMERA_ITEM % (_shots % 2), there.origin, turned, fov])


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


# --- Where things are ------------------------------------------------------------------------------------------

func _ready() -> void:
	_things = Things.new()
	_things.session = session
	add_child(_things)
	if not _things.setup():
		session.log_line("the models of the dice items couldn't be loaded")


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
	cup.layers = _table_light()
	_cups[socket] = cup
	if not p.is_active:
		var hands := Hands.new()
		cup.add_child(hands)
		if hands.setup(p, cup):
			_hands[socket] = hands
	return cup


## If you're looking under your own, that's where you are until you let go.
func _look_at(socket: int) -> void:
	_watched = socket
	if not is_peeking(session.table.local_socket()):
		super(socket)
