## A gamemode where the gun is only for whoever loses: the game itself is played in hands of something else (dice, cards),
## with rules of its own.
##
## To the buckshot game a hand is a load of a single live: it asks for one, and deal() plays the hand instead of showing
## the shell. Charges, dying, coming back and winning stay the game's own.
##
## The host has the only `_dealer`, the rules of the round with everyone's secrets: seats, health, number, turn, starter,
## in_play(), is_over(), play(socket, move) and leave(socket) -> {why, events}, told(socket). A player's machine gets its own part and the
## events. Packets, on session.gd's tell() and ask():
##   "hand"     to each player: {event, turn, mine: what only they get to see, ...}
##   "events"   to everyone: {events, turn}; if there's something in it only some may know (play()'s `secrets`, {socket: ...}),
##              to each player: {events, turn, secret: theirs, {} if there's nothing for them}
##   "refused"  to whoever asked: {why}
##   "move"     to the host: {number: which hand, move: for the dealer's play()}
extends "gun_mode.gd"

const Voice = preload("../voice.gd")

const LIVE := ["live"]
const NEW_HAND := 2.5 # seconds, after someone's left
const SEATS := ["self", "left", "forward", "right"]
const YOUR_MOVE := 60.0 # pixels: how much of the bottom your move takes. Notes go above it, and under your name tag

var _dealer             # host: the round
var _round_index := -1  # host: which one that is
var _screen             # sdk/gun/hand_screen.gd
var _voice: Voice
var _pointer := false   # we've brought up the game's pointer
var _bots := {}


## No items, whatever the host set, unless yours says what to do with them (`items` in needs()): the game's are for the gun.
func tune(customization: Dictionary, fill: bool) -> Dictionary:
	var out := super(customization, fill)
	if needs().get("items", []).any(func(n): return n > 0):
		return out
	for round_props in out.get("round_property_array", []):
		for shell_load in round_props.get("shell_load_properties", []):
			shell_load.number_of_items = 0
	return out


func enter() -> void:
	_voice = Voice.new()
	_voice.session = session
	session.add_child(_voice)
	session.hud.lift_notes(YOUR_MOVE)


func leave() -> void:
	super()
	session.hud.lift_notes(0.0)
	_point(false)
	_dealer = null
	if is_instance_valid(_voice):
		_voice.hush()
		_voice.queue_free()


func aims() -> bool:
	return false


## Host: nobody picks the gun up here. It says who does.
func begin_request(packet: Dictionary) -> bool:
	if session.is_host() and packet.get("packet alias", "") in ["pickup shotgun request", "shoot user request"]:
		return false
	return super(packet)


func shape_load(game_state) -> void:
	for d in [game_state.MAIN_active_sequence_dict, game_state.MAIN_active_sequence_dict_send]:
		d.sequence = LIVE.duplicate()
		d.sequence_visible = LIVE.duplicate()
	game_state.MAIN_active_sequence_dict.sequence_in_shotgun = LIVE.duplicate()
	super(game_state)


## Always a load after a shot: deal() goes on from there.
func turn_over(_from: int, _passing: bool, _empty: bool) -> Dictionary:
	return {"passing": true, "empty": true}


# --- For yours: the host ------------------------------------------------------------------------------------------

## A new round of your rules.
func make_dealer(_sockets: Array, _charges: int, _first: int):
	return null


## Host: the game has moved on to another round than the dealer's.
func _is_stale() -> bool:
	return _dealer == null or _round_index != session.table.round_index()


## As if the gun's still being loaded: or the game passes the turn, and the gun, when someone leaves. False if there's
## nothing to play for any more.
func _keep_the_game_waiting() -> bool:
	var gs = session.table.game_state()
	if gs == null or gs.MAIN_running_win_routine:
		return false
	gs.MAIN_active_sequence_dict.sequence_in_shotgun = LIVE.duplicate() # whoever left may have fired it
	gs.MAIN_shotgun_loading_in_progress = true
	return true


## The dealer for the round being played, with everyone's charges as they are.
func _ready_dealer() -> void:
	var table = session.table
	if _is_stale():
		_round_index = table.round_index()
		var charges := 0
		for s in table.sockets():
			charges = maxi(charges, int(table.props(s).health_on_round_start))
		_dealer = make_dealer(table.sockets(), charges, int(table.game_state().MAIN_active_first_turn_socket))
	_dealer.put_right(_charges(_dealer.seats))


## What a shot, or an item, really did is the game's business: {socket: charges}.
func _charges(sockets: Array) -> Dictionary:
	var out := {}
	for s in sockets:
		var p = session.table.props(s)
		out[s] = int(p.health_current) if p != null else 0
	return out


## A move from someone's machine for the hand being played, or {}. Anything can be in it.
func _move_in(about: String, payload: Dictionary) -> Dictionary:
	if about != "move" or _dealer == null or not payload.get("number") is int or payload.number != _dealer.number:
		return {}
	return payload.move if payload.get("move") is Dictionary else {}


## They do it, and everyone hears what came of it. Returns the events, [] if there was no move or it was refused.
func _let_play(socket: int, move: Dictionary) -> Array:
	if move.is_empty():
		return []
	var done: Dictionary = _dealer.play(socket, move)
	if done.why != "":
		session.tell("refused", {"why": done.why}, socket)
		return []
	_tell_events(done.events, done.get("secrets", {}))
	return done.events


func _tell_events(events: Array, secrets := {}) -> void:
	var news := {"events": events, "turn": _dealer.turn}
	if secrets.is_empty():
		session.tell("events", news)
		return
	for s in session.table.sockets():
		session.tell("events", {"events": events, "turn": _dealer.turn, "secret": secrets.get(s, {})}, s)


## Has anyone left?
func _count_heads() -> void:
	if _dealer == null or _round_index != session.table.round_index():
		return
	for s in _dealer.in_play():
		if session.table.props(s) != null:
			continue
		var gone: Dictionary = _dealer.leave(s)
		if gone.why != "": # they'd won, and the others are still paying: that decides it now
			continue
		_tell_events(gone.events)
		if _dealer.is_over() and not _is_paying(): # the game has the winner
			_dealer = null
			return
		if gone.events[0].called_off:
			_go_on_after(NEW_HAND)


## Someone's still to pay for this hand.
func _is_paying() -> bool:
	return false


## Someone's paying right now: what's next comes after that by itself.
func _gun_is_out() -> bool:
	return false


## A new hand, or whatever's next.
func _go_on() -> void:
	pass


## In a while, unless something else has got it going by then.
func _go_on_after(seconds: float) -> void:
	var number: int = _dealer.number
	session.later(seconds, func():
		if _dealer != null and _dealer.number == number and not _gun_is_out() and session.table.in_match():
			_go_on())


# --- For yours: on every machine ------------------------------------------------------------------------------------

## The game's pointer, for our buttons.
func _point(on: bool) -> void:
	if on == _pointer:
		return
	_pointer = on
	var p = session.table.props(session.table.local_socket())
	if p != null:
		session.table.vars().cursor_state_after_toggle = on
		p.cursor.SetCursor(on, on)


## Who's on your left first.
func _around(sockets: Array) -> Array:
	var rounds = session.table.intermediary().roundManager
	var me: int = session.table.local_socket()
	var out := sockets.duplicate()
	out.sort_custom(func(a, b): return SEATS.find(rounds.GetDirection(me, a)) < SEATS.find(rounds.GetDirection(me, b)))
	return out


func round_won(winner: int) -> void:
	_screen.hide_all()
	_voice.hush()
	_point(false)
	super(winner)


func input(event: InputEvent) -> bool:
	if not session.menu_open() and not session.table.menu_open() and _screen.input(event):
		return true
	return super(event)


func tick(delta: float) -> void:
	super(delta)
	if session.is_host():
		_count_heads()
