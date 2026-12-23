## Where everyone's looking: their head turns with their camera. The game only does that while someone aims, and only
## in three directions. For show: nothing depends on it, and whoever doesn't have the mod just looks ahead.
##
## Every player tells the host, and the host tells everyone, up to ten times a second. That goes over a channel of its
## own, because the game reads one packet per frame from its own: these would hold up everything else. They can get
## lost, but the next one is never far off.
extends Node

const Table = preload("table.gd")

const CHANNEL := 7
const UNRELIABLE := 0 # Steam's k_EP2PSendUnreliable
const FORMAT := 1     # the first byte. Then three for each head: its seat, yaw, pitch.
const EVERY := 0.1    # seconds
const ANYWAY := 1.0   # even if nobody has moved: the last one may not have arrived
const CATCH_UP := 9.0

## In a player's own space (table.gd's seat_of()).
const HEAD := Vector3(15.18, 5.0, 0.0)
const TABLE_TOP := 0.49
const FAR := 30.0     # as good as any, for something that isn't the table

## Degrees: as far as a neck goes.
const MOST := Vector2(105.0, 45.0)
const LOWEST := -55.0

var session          # session.gd
var wire             # what carries it. A test has its own.
var nod := 0.0       # degrees, on top of where your camera points (a gamemode's: bent over something)

var _looks := {}     # seat -> Vector2(yaw to the left, pitch up), in degrees
var _heads := {}     # seat -> {props, parts: [[mesh, its own transform]], now: Vector2}
var _said := {}
var _since_said := 0.0
var _since_changed := 0.0


## Steam's P2P packets, on our channel.
class Wire:
	var _steam: Object = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null

	func put(to: int, data: PackedByteArray) -> void:
		if _steam != null:
			_steam.call("sendP2PPacket", to, data, UNRELIABLE, CHANNEL)

	## [[from, data], ...]
	func take() -> Array:
		var out := []
		while _steam != null and out.size() < 40:
			var size: int = _steam.call("getAvailableP2PPacketSize", CHANNEL)
			if size <= 0:
				break
			var packet: Dictionary = _steam.call("readP2PPacket", size, CHANNEL)
			if packet.get("data") is PackedByteArray:
				out.append([int(packet.get("steam_id_remote", 0)), packet.data])
		return out


func _process(delta: float) -> void:
	if not session.table.in_match():
		return
	if not session.table.vars().mp_debugging: # there's no network in a bot match
		if wire == null:
			wire = Wire.new()
		hear()
		_since_said += delta
		_since_changed += delta
		if _since_said >= EVERY:
			_since_said = 0.0
			say()
	_turn(delta)


## Turns someone's head (bots; everyone else says so themselves).
func put(socket: int, look: Vector2) -> void:
	_looks[socket] = _within(look)


# --- Which way -------------------------------------------------------------------------------------------------

## Where `other`'s head is, in `p`'s own space.
static func head_of(other, p) -> Vector3:
	return Table.seat_of(p).affine_inverse() * (Table.seat_of(other) * HEAD)


## Yaw and pitch from someone's head to `there`, in their own space.
static func direction(there: Vector3) -> Vector2:
	var to := there - HEAD
	return Vector2(rad_to_deg(atan2(to.z, -to.x)), rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())))


## The camera is higher than the head and further in, so it's not the camera's own angle: it's from the head to what
## the camera has in the middle, on the table or beyond.
static func seen_from(eye: Vector3, forward: Vector3) -> Vector3:
	var far := FAR
	if forward.y < 0.0 and eye.y > TABLE_TOP:
		far = minf(far, (eye.y - TABLE_TOP) / -forward.y)
	return eye + forward * far


static func _within(look: Vector2) -> Vector2:
	return Vector2(clampf(look.x, -MOST.x, MOST.x), clampf(look.y, LOWEST, MOST.y))


## It has its own idea of their head while they aim, or use an item: then ours is straight ahead.
static func _moved_by_game(p) -> bool:
	return p.is_holding_shotgun or p.is_shooting or p.is_interacting_with_item or p.is_being_revived or int(p.health_current) <= 0


## Yours.
func mine() -> Vector2:
	var p = session.table.props(session.table.local_socket())
	if p == null or _moved_by_game(p):
		return Vector2.ZERO
	var eye: Transform3D = Table.seat_of(p).affine_inverse() * p.cam.cam.global_transform
	var look := direction(seen_from(eye.origin, -eye.basis.z.normalized()))
	var before: Vector2 = _looks.get(int(p.socket_number), Vector2.ZERO)
	if absf(look.x) > 140.0 and before.x != 0.0: # behind you: don't swing all the way around the front
		look.x = absf(look.x) * signf(before.x)
	look.y += nod
	return _within(look)


# --- Telling each other -----------------------------------------------------------------------------------------

func say() -> void:
	var me: int = session.table.local_socket()
	if me < 0:
		return
	_looks[me] = mine()
	var news := _looks if session.is_host() else {me: _looks[me]}
	news = _rounded(news)
	var to: Array = session.same_mod()
	if to.is_empty():
		return
	if news == _said and _since_changed < ANYWAY:
		return
	_said = news
	_since_changed = 0.0
	var data := pack(news)
	for id in to:
		wire.put(id, data)


func hear() -> void:
	for got in wire.take():
		var looks := unpack(got[1])
		if session.is_host():
			var from: int = session.socket_of(got[0]) # whoever sent it: only their own head
			if looks.size() == 1 and from >= 0 and got[0] in session.same_mod():
				_looks[from] = looks.values()[0]
		elif got[0] == int(session.table.steam().HOST_ID):
			for socket in looks:
				if socket != session.table.local_socket():
					_looks[socket] = looks[socket]


static func _rounded(looks: Dictionary) -> Dictionary:
	var out := {}
	for socket in looks:
		out[socket] = looks[socket].round()
	return out


static func pack(looks: Dictionary) -> PackedByteArray:
	var out := PackedByteArray([FORMAT])
	for socket in looks:
		var at := out.size()
		out.resize(at + 3)
		out.encode_u8(at, socket)
		out.encode_s8(at + 1, int(looks[socket].x))
		out.encode_s8(at + 2, int(looks[socket].y))
	return out


## {} if it isn't one of ours.
static func unpack(data: PackedByteArray) -> Dictionary:
	var out := {}
	if data.size() < 4 or data.size() > 1 + 3 * 8 or data.size() % 3 != 1 or data[0] != FORMAT:
		return out
	for at in range(1, data.size(), 3):
		out[data.decode_u8(at)] = _within(Vector2(data.decode_s8(at + 1), data.decode_s8(at + 2)))
	return out


# --- On this machine ----------------------------------------------------------------------------------------------

func _turn(delta: float) -> void:
	for socket in _looks.keys():
		var p = session.table.props(socket)
		if p == null:
			_looks.erase(socket)
			_heads.erase(socket)
			continue
		if p.is_active: # you don't see your own
			continue
		if not _heads.has(socket) or _heads[socket].props != p:
			_heads[socket] = {"props": p, "parts": _parts(p), "now": Vector2.ZERO}
		var head: Dictionary = _heads[socket]
		head.now = head.now.lerp(Vector2.ZERO if _moved_by_game(p) else _looks[socket], 1.0 - exp(-delta * CATCH_UP))
		var turned := turned_by(head.now)
		for part in head.parts:
			part[0].transform = Transform3D(turned, Vector3.ZERO) * part[1]


## In the space of the game's own "look parent": it faces +Z, and its left is +X.
static func turned_by(look: Vector2) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(look.x)) * Basis(Vector3.RIGHT, deg_to_rad(-look.y))


## Their masks: the one they wear is visible. The name next to it stays where it is, and nothing in the game moves
## these (it turns the node above them when they aim, which adds up).
static func _parts(p) -> Array:
	var out := []
	for model in p.look_manager.parent.get_children():
		for c in model.get_children():
			if c is MeshInstance3D:
				out.append([c, c.transform])
	return out
