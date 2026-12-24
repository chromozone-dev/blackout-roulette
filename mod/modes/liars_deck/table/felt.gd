## Everyone's cards and revolvers on the table, and what your camera does while they're dealt, played, turned over and
## fired. It shows round.gd's events (../rules/round.gd) one after the other, each when the one before is done.
extends "../../../sdk/gun/tabletop.gd"

const Heads = preload("../../../sdk/heads.gd")
const CloseLight = preload("../../../sdk/fx/close_light.gd")
const Volley = preload("../../../sdk/gun/volley.gd")
const Cards = preload("../rules/cards.gd")
const Hand = preload("../rules/hand.gd")
const Fan = preload("fan.gd")
const Card = preload("card.gd")
const Deck = preload("deck.gd")
const Grip = preload("grip.gd")
const Tally = preload("tally.gd")
const Guns = preload("../rules/guns.gd")

## In a player's own space (sdk/table.gd's seat_of()): where they play their cards, on the flat ring between the plate and
## the tray, and the deck on the plate.
const PLACE := Vector3(4.35, 0.49, 0.0)
const DECK := Vector3(0, 0.49, 0)
const OWNER := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)) # its owner is at a fan's +Z
## Somebody else's hand, in front of their chest: they see the fronts, and you the backs.
const THEIRS := [Vector3(11.4, 2.75, 0.0), -0.35]

## Your own hand, in what the camera sees: it's this high from top to bottom, whatever the field of view.
const VIEW := 3.6
const MINE_SIZE := 0.62
const MINE_UP := Vector3(0, -0.44, 0)  # on your turn, above the buttons
const MINE_LOW := Vector3(0, -1.62, 0) # the rest of the time: enough to know what you have
const MINE_LEAN := -0.12

const CAMERA_DEAL := ["blackout deal", Vector3(11.5, 9.5, 0.0), Vector3(-46.0, 90.0, 0.0), 48.0]
## Over the cards someone played, from your side.
const CAMERA_CARDS := ["blackout cards", Vector3(5.0, 6.2, 0.0), Vector3(-50.0, 90.0, 0.0), 42.0]
const CAMERA_WATCH := "select opponent" # the game's own: the whole table

## Seconds.
const DEALING := 0.45    # until the camera's there
const HANDED := 0.5
const SAID := 1.05       # what they say while they play
const CALLED := 1.1      # to hear it
const OVER := 0.7        # to get above the cards
const EACH := 0.56       # one card turned over
const VERDICT := 1.7     # to let it sink in
const TAKE := 1.1        # a revolver from the table
const POINT := 0.9       # it's up, and points at someone
const HOLD := 1.0        # and stays there. Then the hammer
const COCK := 0.45
const CLICKED := 1.7     # nothing happened
const HIT := 3.4         # something did: the game's own dying takes this long
const COUNTED := 0.45    # until a click is

signal asked(rank: int)  # they're being dealt: this is what the hand's about
signal shown             # the cards have been turned over, and everyone's had a look

var voice                # sdk/voice.gd
var _deck: Deck
var _fans := {}          # socket -> Fan
var _grips := {}         # socket -> Grip, for everyone but you
var _tally: Tally
var _unloaded := {}      # whose revolver needs a round
var _my_turn := false
var _mine := MINE_LOW    # where your hand is in the view, right now


# --- How long things take: the host waits for this ---------------------------------------------------------------

## From a call to the first trigger, or to where someone has to pick someone.
static func seconds_of_call(call: Dictionary) -> float:
	return CALLED + OVER + 0.4 + call.cards.size() * EACH + VERDICT


static func seconds_of_shots(event: Dictionary) -> float:
	var themselves: bool = event.shots.any(func(s): return s.shooter == s.target)
	return (TAKE if themselves else 0.0) + POINT + HOLD + COCK + (HIT if event.shots.any(func(s): return s.live) else CLICKED)


# --- Step by step ---------------------------------------------------------------------------------------------------

func hand(event: Dictionary, mine: Array) -> void:
	then(_hand.bind(event, mine))


## `line`: what they say. `seed`: how the cards come to lie, the same everywhere.
func play(event: Dictionary, line: String, seed: int) -> void:
	then(_play.bind(event, line, seed))


func call_out(event: Dictionary, line: String) -> void:
	then(_call_out.bind(event, line))


## They all have someone to pick, and their revolver in their hand.
func draw_guns(sockets: Array) -> void:
	then(_draw_guns.bind(sockets))


func fire(event: Dictionary) -> void:
	then(_fire.bind(event))


## The hand's over, one way or another.
func clear() -> void:
	then(_clear)


## A new round: every revolver's empty.
func unload_all(sockets: Array) -> void:
	for s in sockets:
		_unloaded[s] = true


## They've left.
func remove(socket: int) -> void:
	if _fans.has(socket):
		_fans[socket].queue_free()
		_fans.erase(socket)
	if _grips.has(socket):
		_grips[socket].queue_free()
		_grips.erase(socket)


## It's up to you, or not any more.
func your_turn(on: bool) -> void:
	_my_turn = on


## Your own cards, or null.
func my_fan() -> Fan:
	return _fans.get(session.table.local_socket())


## The corner of one of your cards, where nothing's in front of it (testing).
func where_on_screen(card: int) -> Vector2:
	return _me().cam.cam.unproject_position(my_fan().hand[card].global_transform * Vector3(-0.42, 0.6, 0))


## Look at someone, to shoot them.
func look_at_them(socket: int) -> void:
	_look_at(socket)


func _hand(event: Dictionary, mine: Array) -> void:
	_my_turn = false
	var me: int = session.table.local_socket()
	for s in _fans:
		_let_go(s)
		_fans[s].clear()
	for p in session.table.all_props():
		var gun = looks.own(int(p.socket_number))
		if gun != null:
			if event.cards.has(int(p.socket_number)):
				gun.rest()
			else:
				gun.lie_low()
	for s in event.clicks:
		_counts().put(s, event.clicks[s])
	_camera(CAMERA_DEAL)
	session.dev.debug_snapshots("deck_hand", [0.7, 1.3, 2.0, 2.6, 3.4, 4.4, 5.4])
	await _load_guns(event.cards.keys())
	asked.emit(event.rank)
	var deck := _the_deck()
	if deck != null:
		deck.show()
		await _wait(DEALING)
		await deck.shuffle()
	var last: Fan = null
	for s in event.cards:
		var fan := _fan(s)
		if fan != null:
			last = fan
			fan.deal(mine if s == me and not mine.is_empty() else _unknown(event.cards[s]), fan.to_local(_middle()))
	if deck != null:
		for i in Cards.EACH:
			deck.deal_one_each(event.cards.size())
			await _wait(Fan.NEXT)
	await _wait(Fan.DEAL + 0.15)
	for s in event.cards:
		if _fans.has(s):
			_pick_up(s)
	await _wait(HANDED)


## Whoever's is empty: in the first hand everyone's.
func _load_guns(sockets: Array) -> void:
	var loading := sockets.filter(func(s): return _unloaded.has(s) and looks.own(s) != null)
	_unloaded = {}
	for s in loading:
		looks.own(s).load_one()
	if not loading.is_empty():
		await _wait(looks.own(loading[0]).LOAD)


func _pick_up(socket: int) -> void:
	if _grips.has(socket):
		_grips[socket].holding = true
	await _fans[socket].hold(true)


func _let_go(socket: int) -> void:
	if _grips.has(socket):
		_grips[socket].holding = false


func _play(event: Dictionary, line: String, seed: int) -> void:
	if event.player == session.table.local_socket():
		_my_turn = false
	voice.say(event.player, line, SAID)
	for s in _fans: # nobody called the ones before: only these can be, now
		_toss(_fans[s].give_up_played())
	if _fans.has(event.player):
		await _fans[event.player].play(event.which, seed)
		if event.left == 0:
			_let_go(event.player)
	await _wait(SAID - 0.55)


func _call_out(event: Dictionary, line: String) -> void:
	_my_turn = false
	_look_at(event.caller)
	session.dev.debug_snapshots("deck_call", [0.9, 1.6, 2.2, 2.8, 3.6, 4.6])
	await voice.say(event.caller, line, CALLED)
	for s in _fans: # nobody needs theirs any more, and what's turned over needs the room
		_let_go(s)
		_toss(_fans[s].give_up_hand())
	var there := _seen_from_me(event.player) * PLACE
	_camera([CAMERA_CARDS[0], CAMERA_CARDS[1] + Vector3(there.x, 0, there.z), CAMERA_CARDS[2], CAMERA_CARDS[3]])
	await _wait(OVER)
	var fan: Fan = _fans.get(event.player)
	if fan != null:
		await fan.show_played(event.cards, _turn_to_me(event.player))
		for i in fan.played.size():
			if event.verdict != Hand.TRUE and not Cards.counts(event.cards[i], event.rank):
				fan.played[i].point_out()
	shown.emit()
	await _wait(VERDICT)


func _draw_guns(sockets: Array) -> void:
	for s in sockets:
		if looks.own(s) != null:
			looks.own(s).take()
	session.dev.debug_snapshots("deck_draw", [0.8, 1.6])
	if sockets.size() == 1:
		_look_at(sockets[0])
	else:
		_watch()
	await _wait(TAKE - 0.4)


## Out of play.
func _toss(cards: Array[Card]) -> void:
	if _deck != null:
		_deck.take(cards)
	else:
		for c in cards:
			c.queue_free()


## All of them at once.
func _fire(event: Dictionary) -> void:
	var me: int = session.table.local_socket()
	var shots: Array = event.shots.filter(func(s): return looks.own(s.shooter) != null)
	var themselves: bool = event.shots.any(func(s): return s.shooter == s.target)
	session.dev.debug_snapshots("deck_fire_%s" % ("self" if themselves else "%d" % shots.size()), [0.9, 1.9, 2.9, 3.5, 3.6, 3.7, 4.2, 5.0])
	_aim_camera(event.shots, me)
	if themselves:
		for shot in shots:
			looks.own(shot.shooter).take()
		await _wait(TAKE)
	for shot in shots:
		var at = session.table.props(shot.target)
		if shot.shooter == shot.target:
			looks.own(shot.shooter).point_at_self()
		elif at != null:
			looks.own(shot.shooter).point_at(Table.seat_of(at) * Heads.HEAD)
	await _wait(POINT + HOLD)
	for shot in shots:
		looks.own(shot.shooter).cock()
	await _wait(COCK)
	Volley.fire(session, looks, event.shots)
	for shot in event.shots:
		if shot.live:
			_unloaded[shot.shooter] = true
	var hit: bool = event.shots.any(func(s): return s.live)
	await _wait(COUNTED)
	for shot in event.shots:
		_counts().put(shot.shooter, 0 if shot.live else Guns.CHAMBERS - shot.one_in + 1)
	await _wait((HIT if hit else CLICKED) - 0.9 - COUNTED)
	for shot in shots:
		if looks.own(shot.shooter) != null:
			looks.own(shot.shooter).put_back()
	await _wait(0.5)


func _aim_camera(shots: Array, me: int) -> void:
	var mine: Array = shots.filter(func(s): return s.shooter == me)
	if not mine.is_empty() and mine[0].target != me:
		_look_at(mine[0].target)
	elif shots.size() == 1 and shots[0].shooter != me and shots[0].shooter == shots[0].target:
		_look_at(shots[0].shooter)
	else:
		_watch()


func _watch() -> void:
	var p = _me()
	if p != null:
		p.cam.BeginLerp(CAMERA_WATCH, true)


func _clear() -> void:
	_my_turn = false
	for s in _fans:
		_let_go(s)
		_fans[s].clear()
	if _deck != null:
		_deck.hide()
	if _tally != null:
		_tally.clear()


# --- Where things are ----------------------------------------------------------------------------------------------------

static func _unknown(count: int) -> Array:
	var out := []
	out.resize(count)
	out.fill(Cards.UNKNOWN)
	return out


func _middle() -> Vector3:
	var p = _me()
	return (Table.seat_of(p) if p != null else Transform3D.IDENTITY) * (DECK + Vector3(0, 0.3, 0))


## Their place at the table, in your own space.
func _seen_from_me(socket: int) -> Transform3D:
	var me = _me()
	var them = session.table.props(socket)
	return Table.seat_of(me).affine_inverse() * Table.seat_of(them) if me != null and them != null else Transform3D.IDENTITY


## How far you sit around the table from them.
func _turn_to_me(socket: int) -> float:
	var me := (_seen_from_me(socket).basis * OWNER).inverse() * Vector3.RIGHT # you're at your own +X
	return atan2(me.x, me.z)


func _counts() -> Tally:
	if _tally == null:
		_tally = Tally.new()
		_tally.session = session
		add_child(_tally)
	return _tally


func _the_deck() -> Deck:
	var any := _fan(session.table.local_socket())
	if _deck == null and any != null:
		_deck = Deck.new()
		add_child(_deck)
		_deck.global_transform = Table.seat_of(_me()) * Transform3D(OWNER, DECK)
		_deck.build(any)
	return _deck


func _fan(socket: int) -> Fan:
	if _fans.has(socket):
		return _fans[socket]
	var p = session.table.props(socket)
	if p == null:
		return null
	var fan := Fan.new()
	add_child(fan)
	fan.layers = _table_light()
	if not fan.build(session.base_dir):
		session.log_line("the cards' model couldn't be loaded")
	fan.sounds.bus = p.shotgun.speaker_live.bus
	fan.global_transform = Table.seat_of(p) * Transform3D(OWNER, PLACE)
	_fans[socket] = fan
	if p.is_active:
		fan.held_layers = CloseLight.OURS
		CloseLight.shine_on(fan.palm)
	else:
		fan.held_layers = fan.layers
		fan.palm.global_transform = Table.seat_of(p) * Transform3D(OWNER * Basis(Vector3.RIGHT, THEIRS[1]), THEIRS[0])
		var grip := Grip.new()
		fan.add_child(grip)
		if grip.setup(p, fan.palm):
			_grips[socket] = grip
	return fan


## Your own hand goes where your camera goes.
func _process(delta: float) -> void:
	var fan := my_fan()
	var p = _me()
	if fan == null or p == null:
		return
	_mine = _mine.lerp(MINE_UP if _my_turn else MINE_LOW, 1.0 - exp(-9.0 * delta))
	var camera: Camera3D = p.cam.cam
	var away := VIEW / 2.0 / tan(deg_to_rad(camera.fov) / 2.0)
	fan.palm.global_transform = camera.global_transform.orthonormalized() \
		* Transform3D(Basis(Vector3.RIGHT, MINE_LEAN).scaled(Vector3.ONE * MINE_SIZE), _mine + Vector3(0, 0, -away))
