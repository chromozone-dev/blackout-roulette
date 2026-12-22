## Double Barrel: two shells, one live and one blank, and the player picks the barrel.
##
## The game only knows a queue of shells and always fires the first. So the player's choice rides
## on their request (REQUEST: "blackout_barrel"), the host moves that barrel's shell to the front
## of the queue before the game answers, and marks the answer with the barrel for everyone else.
## The same goes for the items that touch "the chambered shell": magnifying glass, beer, inverter.
##
## The gun reloads as soon as there's no live left in it, so nobody gets a turn with a known blank.
## Once a round each player can fire both barrels: a sure hit (unless someone's been inverting),
## and with two lives it hits twice as hard. With Last Call on, it costs a drink.
extends RefCounted

const LEFT := 0
const RIGHT := 1
const BOTH := 2
const NAMES := ["LEFT", "RIGHT", "BOTH"]

const KEY := "blackout_barrel"
const LIVES_KEY := "blackout_lives" ## on a shot: how many live shells it fired

const LIVE := "live"
const BLANK := "blank"
const GameItems = preload("../../../sdk/gun/game_items.gd")
## The items that touch a shell.
const AIMED_ITEMS := [GameItems.MAGNIFIER, GameItems.BEER, GameItems.INVERTER]

## Everyone: which barrels still hold a shell, and who has fired both this round.
var loaded := [false, false]
var fired_both := {} # socket -> true
## Everyone: the barrel you've picked. Yours only; it travels with your requests.
var selected := LEFT
## Host: the barrel each shell in the game's queue sits in.
var _order: Array = []
## Host: the choice on the request being answered right now (-1 = none).
var _answering := -1


# --- Everyone -----------------------------------------------------------------------------------

func load_shells() -> void:
	loaded = [true, true]
	_order = [LEFT, RIGHT]


func new_round() -> void:
	fired_both.clear()


func can_fire_both(socket: int) -> bool:
	return loaded[LEFT] and loaded[RIGHT] and not fired_both.has(socket)


## The barrels `socket` can pick from. Both only with the gun in hand.
func choices(socket: int, holding_gun: bool) -> Array:
	var out := [LEFT, RIGHT].filter(func(b): return loaded[b])
	if holding_gun and can_fire_both(socket):
		out.append(BOTH)
	return out


## Moves your choice along (step 1 or -1), or just makes sure it's one you can make (step 0).
func select(step: int, socket: int, holding_gun: bool) -> void:
	var c := choices(socket, holding_gun)
	if c.is_empty():
		return
	var i := c.find(selected)
	if i < 0:
		selected = c[0]
	elif step != 0:
		selected = c[posmod(i + step, c.size())]


## A shell (or two) left the gun.
func spend(barrel: int, socket: int = -1) -> void:
	if barrel == BOTH:
		loaded = [false, false]
		fired_both[socket] = true
	elif barrel in [LEFT, RIGHT]:
		loaded[barrel] = false


# --- Requests (the player who acts) ---------------------------------------------------------------

static func is_shot_request(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "shoot user request"


static func is_item_request(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "interact with item request" and int(packet.get("item_id", -1)) in AIMED_ITEMS


## Puts your choice on a request that needs one. Requests keep the choice they already carry.
func mark_request(packet: Dictionary) -> void:
	if (is_shot_request(packet) or is_item_request(packet)) and not packet.has(KEY):
		packet[KEY] = selected


# --- The host ---------------------------------------------------------------------------------------

## Between begin and end the game answers this request. Moves the chosen shell to the front of
## `queue` (the game's own array). A choice that can't be made falls back to a loaded barrel.
func begin(request: Dictionary, queue: Array) -> void:
	_answering = -1
	if not (is_shot_request(request) or is_item_request(request)) or queue.is_empty() or _order.size() != queue.size():
		return
	var want := int(request.get(KEY, LEFT)) if request.get(KEY, LEFT) is int else LEFT
	if want == BOTH and is_shot_request(request) and queue.size() == 2 and not fired_both.has(int(request.get("sent_from_socket", -1))):
		if queue[0] != LIVE and queue[1] == LIVE:
			_to_front(1, queue) # the game reads the outcome off the first shell
		_answering = BOTH
		return
	var at := _order.find(want)
	if at < 0:
		at = 0
	_to_front(at, queue)
	_answering = _order[0]


func end() -> void:
	_answering = -1


## Marks the game's answer with the barrel, and with what it means for the turn. True if it did.
func stamp(packet: Dictionary, queue: Array) -> bool:
	if _answering < 0 or packet.has(KEY) or queue.is_empty():
		return false
	var alias := String(packet.get("packet alias", ""))
	if alias == "shoot user":
		var fired := queue.size() if _answering == BOTH else 1
		packet[KEY] = _answering
		packet[LIVES_KEY] = queue.slice(0, fired).count(LIVE)
		if not LIVE in queue.slice(fired): # nothing worth keeping: reload
			packet.shooter_sequence_length_after_eject = 0
			packet.ending_turn_after_shot = true
		return true
	if alias == "interact with item" and int(packet.get("item_id", -1)) in AIMED_ITEMS:
		packet[KEY] = _answering
		if int(packet.item_id) == GameItems.BEER and not LIVE in queue.slice(1):
			packet.ending_turn_after_item_use = true
		return true
	return false


## The game just took the first shell out of `queue`. Takes the rest out too if they're spent with
## it (both barrels) or there's no live among them.
func removed(barrel: int, queue: Array) -> void:
	_order.pop_front()
	if barrel == BOTH or not LIVE in queue:
		queue.clear()
		_order.clear()


func _to_front(at: int, queue: Array) -> void:
	if at == 0:
		return
	queue.push_front(queue.pop_at(at))
	_order.push_front(_order.pop_at(at))


# --- Reading answers ----------------------------------------------------------------------------------

## The barrel on a packet from the host, or -1.
static func of(packet: Dictionary) -> int:
	var b = packet.get(KEY, -1)
	return int(b) if b is int and b >= LEFT and b <= BOTH else -1


static func lives_of(packet: Dictionary) -> int:
	return int(packet.get(LIVES_KEY, 0))
