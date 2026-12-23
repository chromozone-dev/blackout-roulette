## Liar's Dice: five dice each, under a cup. You bid on what's under all of them together, call the last bidder a liar,
## or call the bid spot on. Then every cup comes up, and whoever was wrong puts the revolver to their own head: there's a
## live in it. If it was spot on, everyone else does. Last one alive wins the round.
##
## To the game a hand is a load of a single live: it asks for one, deal() plays the hand instead, and the host has the
## loser fire. With more than one to pay, the next load is the next one's. So the charges, dying, coming back and
## winning are all the game's own.
##
## The host has the only round.gd, with everyone's dice. A player's machine gets its own dice and the events, and
## nothing else (rules/seen.gd). Packets, on session.gd's tell() and ask():
##   "hand"     to each player: {event, turn, mine: their dice, lies: how the dice lie}
##   "events"   to everyone: {events, turn}
##   "pay"      to everyone: {socket}: the gun turns to them
##   "refused"  to whoever asked: {why}
##   "peek"     to everyone: {socket, on}: they're looking under their cup. What's there stays with them.
##   "move"     to the host: {number: which hand, move: for round.gd's play()}
##   "peek"     to the host: {number, on}
extends "../../sdk/gun/gun_mode.gd"

const Bids = preload("rules/bids.gd")
const Round = preload("rules/round.gd")
const Seen = preload("rules/seen.gd")
const Bot = preload("rules/bot.gd")
const Cups = preload("table/cups.gd")
const DiceScreen = preload("ui/screen.gd")
const Looks = preload("../../sdk/gun/revolver/looks.gd")

const INFO := {
	"id": "liars_dice", "title": "LIAR'S DICE", "everyone": true,
	"about": "Five dice each under a cup. Bid on what's under all of them, call the bluff, or call it spot on. The loser takes the live. Everyone needs the mod.",
}
## With fewer players, more charges make a round as long (docs/liars-dice.md).
const CHARGES := {2: 4, 3: 3, 4: 2}
const LIVE := ["live"]

## Seconds, for the host.
const TO_THE_GUN := 1.3  # it turns to whoever pays
const TO_THE_SHOT := 2.0 # they pick it up
const NEW_HAND := 2.5    # after someone's left

const PEEK_KEY := KEY_E  # hold it; X on a controller
const NOD := -20.0       # how far your head goes down over your cup, for the others

var seen := Seen.new()
var _cups: Cups
var _screen: DiceScreen
var _looks: Looks
var _dealer: Round       # host
var _round_index := -1  # host: the round _dealer is for
var _payer := -1        # host: they have the gun, or are about to
var _payers: Array = [] # host: who has to after them
var _fired := false     # host: it has gone off
var _unpaid: Array = [] # every machine: whose turn with the gun is still to come
var _call := {}         # the one being shown
var _pointer := false   # we've brought up the game's pointer
var _peeking := false   # you, right now
var _bot_peeks := false # testing: your seat's bot is holding the key
var _bots := {}


func needs() -> Dictionary:
	var players: int = session.table.sockets().size() if session != null else 4
	return {"charges": CHARGES.get(players, 2), "text": "2 charges each (3 with three players, 4 with two)"}


## No items, whatever the host set: they're all for the gun.
func tune(customization: Dictionary, recommended: bool) -> Dictionary:
	var out := super(customization, recommended)
	for round_props in out.get("round_property_array", []):
		for shell_load in round_props.get("shell_load_properties", []):
			shell_load.number_of_items = 0
	return out


func banner() -> Array:
	return ["FIVE DICE EACH, ONES ARE WILD", "BID HIGHER, CALL THE LIAR, OR CALL IT SPOT ON"]


func enter() -> void:
	seen = Seen.new(session.table.local_socket())
	_cups = Cups.new()
	_cups.session = session
	_cups.counted.connect(func(found): _screen.show_count(found))
	_cups.shown.connect(func(): _screen.show_verdict(_call))
	session.add_child(_cups)
	_screen = DiceScreen.new()
	_screen.name_of = session.table.name_of
	_screen.chosen.connect(_choose)
	_screen.hide_all()
	session.add_child(_screen)
	_looks = Looks.new()
	_looks.session = session
	_looks.about = "FOR WHOEVER LOSES THE HAND."
	session.add_child(_looks)
	_cups.looks = _looks


func leave() -> void:
	_point(false)
	session.heads.nod = 0.0
	for n in [_cups, _screen]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(_looks):
		_looks.remove()
	_looks = null
	_dealer = null


func aims() -> bool:
	return false


# --- The host runs the hands -----------------------------------------------------------------------------------

func shape_load(game_state) -> void:
	for d in [game_state.MAIN_active_sequence_dict, game_state.MAIN_active_sequence_dict_send]:
		d.sequence = LIVE.duplicate()
		d.sequence_visible = LIVE.duplicate()
	game_state.MAIN_active_sequence_dict.sequence_in_shotgun = LIVE.duplicate()
	super(game_state)


## Every machine: the game wants the gun loaded. After a shot, or to begin with.
func deal() -> bool:
	_unpaid = _unpaid.filter(func(s): return session.table.props(s) != null)
	if _unpaid.is_empty(): # or it goes straight on to the next one
		session.table.intermediary().centerpiece.MoveToLoadingDock()
	if session.is_host() and (_payer < 0 or _fired):
		_go_on()
	return true


## Host: whoever still has to pay, or a new hand.
func _go_on() -> void:
	var table = session.table
	var gs = table.game_state()
	if gs == null or gs.MAIN_running_win_routine:
		return
	gs.MAIN_active_sequence_dict.sequence_in_shotgun = LIVE.duplicate() # whoever left may have fired it
	# As if it's still being loaded: or the game passes the turn, and the gun, when someone leaves.
	gs.MAIN_shotgun_loading_in_progress = true
	_payers = _payers.filter(func(s): return table.props(s) != null)
	if _dealer == null or _round_index != table.round_index() or _payers.is_empty():
		_next_hand()
	else:
		_pay(_payers.pop_front())


## In a while, unless something else has got it going by then.
func _go_on_after(seconds: float) -> void:
	var number := _dealer.number
	session.later(seconds, func():
		if _dealer != null and _dealer.number == number and _payer < 0 and session.table.in_match():
			_go_on())


func _next_hand() -> void:
	var table = session.table
	var gs = table.game_state()
	_payer = -1
	_payers = []
	if _dealer == null or _round_index != table.round_index():
		_round_index = table.round_index()
		var charges := 0
		for s in table.sockets():
			charges = maxi(charges, int(table.props(s).health_on_round_start))
		_dealer = Round.new(table.sockets(), charges, {}, session.rng, int(gs.MAIN_active_first_turn_socket))
	for s in _dealer.seats: # what the shot really did is the game's business
		var p = table.props(s)
		_dealer.health[s] = int(p.health_current) if p != null else 0
	var shaken := _dealer.shake()
	if shaken.why != "":
		session.log_line("no hand: %s" % shaken.why)
		return
	var lies := randi() # not from session.rng: this one goes to everyone, and the dice came from that
	for s in table.sockets():
		session.tell("hand", {"event": shaken.events[0], "turn": _dealer.turn, "mine": _dealer.told(s).mine, "lies": lies}, s)


func asked(socket: int, about: String, payload: Dictionary) -> void:
	if _dealer == null or not payload.get("number") is int or payload.number != _dealer.number:
		return
	if about == "peek" and payload.get("on") is bool and _dealer.turn >= 0 and socket in _dealer.in_play():
		session.tell("peek", {"socket": socket, "on": payload.on})
	if about != "move" or not payload.get("move") is Dictionary:
		return
	var done := _dealer.play(socket, payload.move)
	if done.why != "":
		session.tell("refused", {"why": done.why}, socket)
		return
	session.tell("events", {"events": done.events, "turn": _dealer.turn})
	for e in done.events:
		if e.type == "call":
			_payers = e.losers.duplicate()
			_go_on_after(Cups.seconds_of(e))


## The gun turns to them, they pick it up, and it goes off.
func _pay(socket: int) -> void:
	_payer = socket
	_fired = false
	session.tell("pay", {"socket": socket})
	session.later(TO_THE_GUN, _game_says.bind(socket, "pickup shotgun", 11, {}))
	session.later(TO_THE_GUN + TO_THE_SHOT, _game_says.bind(socket, "shoot user", 13, {
		"shooter_socket_self": socket, "shooter_socket_target": socket, "shooter_shell": LIVE[0],
		"shooter_sequence_length_after_eject": 0, "shooter_socket_target_direction": "self",
		"barrel_sawed_off": false, "ending_turn_after_shot": true,
	}))


## The game's own packets, as its host sends them when someone clicks.
func _game_says(socket: int, alias: String, id: int, more: Dictionary) -> void:
	if _payer != socket or session.table.props(socket) == null:
		return
	var packet := {"packet category": "MP_UserInstanceProperties", "packet alias": alias, "sent_from": "host", "packet_id": id, "sent_from_socket": socket}
	packet.merge(more)
	var packets = session.table.packets()
	packets.send_p2p_packet(0, packet)
	packets.PipeData(packet)


## Always a load after a shot: deal() goes on from there.
func turn_over(_from: int, _passing: bool, _empty: bool) -> Dictionary:
	return {"passing": true, "empty": true}


## Host: has anyone left?
func _count_heads() -> void:
	if _dealer == null or _round_index != session.table.round_index():
		return
	for s in _dealer.in_play():
		if session.table.props(s) != null:
			continue
		var gone := _dealer.leave(s)
		if gone.why != "": # they'd won, and the others are still paying: that decides it now
			continue
		session.tell("events", {"events": gone.events, "turn": _dealer.turn})
		if _dealer.is_over() and _payer < 0 and _payers.is_empty(): # the game has the winner
			_dealer = null
			return
		if gone.events[0].called_off:
			_go_on_after(NEW_HAND)
	if _payer >= 0 and session.table.props(_payer) == null:
		_payer = -1
		_go_on_after(NEW_HAND)


# --- On every machine ----------------------------------------------------------------------------------------------

func receive(about: String, payload: Dictionary) -> void:
	session.dev.touch()
	match about:
		"hand":
			_hear_hand(payload)
		"events":
			for e in payload.events:
				_hear(e, int(payload.turn))
		"pay":
			_turn_gun_to(int(payload.socket))
		"peek":
			if int(payload.socket) != seen.me and seen.turn >= 0: # yours went up when you pressed the key
				_cups.peek(int(payload.socket), bool(payload.on))
		"refused":
			_screen.refuse(String(payload.why))
			_point(_screen.asking())


func _hear_hand(payload: Dictionary) -> void:
	var event: Dictionary = payload.event
	seen.me = session.table.local_socket()
	seen.hear(event, int(payload.turn), payload.mine)
	_unpaid = []
	session.log_line("hand %d: %s to open%s" % [event.number, session.table.name_of(event.starter), ", you have %s" % [seen.mine] if session.args.has("autoplay") else ""])
	session.table.game_state().FreeLookCameraForAllUsers_Enable()
	_screen.shaking(seen)
	_cups.hand(event, seen.mine, int(payload.lies))
	_cups.turn_to(seen.turn)
	_cups.then(_show_turn.bind(seen.number, 0))
	for a in playing():
		a.on_hand(event)


func _hear(event: Dictionary, turn: int) -> void:
	match event.type:
		"bid":
			seen.hear(event, turn)
			session.log_line("%s bids %s" % [session.table.name_of(event.player), Bids.words(event.count, event.face)])
			_cups.turn_to(turn)
			_cups.then(_show_turn.bind(seen.number, seen.bids.size()))
			for a in playing():
				a.on_bid(event)
		"call":
			seen.hear(event, turn)
			_on_call(event)
		"left":
			seen.hear(event, turn)
			_cups.remove(event.player)
			_point(false)
			_screen.hide_all()
			if event.called_off:
				session.hud.show_note("%s left. This hand doesn't count." % session.table.name_of(event.player).capitalize(), 5.0)
			for a in playing():
				a.on_left(event)


## You look under your cup for as long as you hold the key, and everyone can see that you do.
func _peek(on: bool) -> void:
	if on == _peeking:
		return
	_peeking = on
	_cups.peek(seen.me, on)
	_screen.peek(on)
	session.heads.nod = NOD if on else 0.0
	session.ask("peek", {"number": seen.number, "on": on})


func _wants_to_peek() -> bool:
	if seen.mine.is_empty() or seen.turn < 0 or _cups.busy() or session.menu_open() or session.table.menu_open():
		return false
	return _bot_peeks or Input.is_physical_key_pressed(PEEK_KEY) or Input.get_connected_joypads().any(func(j): return Input.is_joy_button_pressed(j, JOY_BUTTON_X))


func _choose(move: Dictionary) -> void:
	_point(false)
	session.ask("move", {"number": seen.number, "move": move})


## Unless more has happened since.
func _show_turn(number: int, bids: int) -> void:
	if seen.number != number or seen.bids.size() != bids or seen.turn < 0:
		return
	_screen.show_turn(seen)
	session.dev.debug_snapshots("dice_turn_%s" % ("mine" if seen.my_turn() else "theirs"), [0.9])
	_point(_screen.asking())


func _on_call(event: Dictionary) -> void:
	session.log_line("%s calls %s %s on %s: there are %d, %s to pay" % [session.table.name_of(event.caller), session.table.name_of(event.bidder),
		"a liar" if event.call == Round.Hand.LIAR else "spot on", Bids.words(event.count, event.face), event.found,
		", ".join(event.losers.map(session.table.name_of))])
	_call = event
	_unpaid = event.losers.duplicate()
	_point(false)
	_cups.then(_screen.show_call.bind(event))
	_cups.call_out(event)
	_cups.then(func():
		for a in playing():
			a.on_call(event))


func _turn_gun_to(socket: int) -> void:
	_screen.hide_all()
	_unpaid.erase(socket)
	session.table.game_state().MAIN_active_current_turn_socket = socket
	session.table.intermediary().centerpiece.MoveToSocket(socket)
	session.dev.debug_snapshots("dice_pay_%s" % ("mine" if socket == seen.me else "theirs"), [1.0, 2.5, 3.6, 5.0, 6.0, 7.5])
	_cups.turn_to(socket)


func gun_moved(props, what: String) -> void:
	_looks.move(props, what)


func shot_fired(shooter: int, target: int, shell: String, damage: int, packet: Dictionary) -> Dictionary:
	_fired = true
	_looks.pull(shooter, shell == LIVE[0])
	return super(shooter, target, shell, damage, packet)


func round_won(winner: int) -> void:
	seen.over()
	_payer = -1
	_payers = []
	_unpaid = []
	_screen.hide_all()
	_point(false)
	super(winner)


## The game's pointer, for our buttons.
func _point(on: bool) -> void:
	if on == _pointer:
		return
	_pointer = on
	var p = session.table.props(session.table.local_socket())
	if p != null:
		session.table.vars().cursor_state_after_toggle = on
		p.cursor.SetCursor(on, on)


func input(event: InputEvent) -> bool:
	if not session.menu_open() and not session.table.menu_open() and _screen.input(event):
		return true
	return super(event)


func tick(delta: float) -> void:
	super(delta)
	_peek(_wants_to_peek())
	if session.is_host():
		_count_heads()


# --- Bots (testing) ----------------------------------------------------------------------------------------------------

func bot_turn() -> int:
	return _dealer.turn if _dealer != null and seen.number == _dealer.number and not _cups.busy() else -1


func _bot_peek(socket: int, seconds: float) -> void:
	_bot_peeks = socket == seen.me
	if not _bot_peeks:
		session.heads.put(socket, Vector2(0, NOD * 2))
		asked(socket, "peek", {"number": _dealer.number, "on": true})
	session.dev.debug_snapshots("dice_peek_%s" % ("mine" if _bot_peeks else "theirs"), [seconds - 0.2])
	await session.get_tree().create_timer(seconds).timeout
	_bot_peeks = false
	if socket != seen.me and _dealer != null:
		asked(socket, "peek", {"number": _dealer.number, "on": false})


func play_bot(socket: int, rng: RandomNumberGenerator) -> void:
	if not _bots.has(socket):
		_bots[socket] = Bot.new(Bot.STYLES.keys()[socket % Bot.STYLES.size()], rng)
	if rng.randf() < 0.5 or session.args.has("shots"):
		await _bot_peek(socket, rng.randf_range(0.9, 1.7))
		if bot_turn() != socket: # someone left
			return
	var rigged := _dealer.spot_on_soon() if session.args.has("spot-on") else {} # testing
	var move: Dictionary = _bots[socket].move(_dealer.told(socket)) if rigged.is_empty() else rigged
	if socket != seen.me:
		asked(socket, "move", {"number": _dealer.number, "move": move})
		return
	if session.args.has("me-liar") and not seen.standing().is_empty(): # testing: you never believe anyone
		move = {"move": Round.Hand.LIAR}
	await session.dev.click_all(_screen.buttons_for(move)) # your own seat does it for real
	if _screen.asking():
		session.log_line("FAILED: clicking %s did nothing" % move)
		asked(socket, "move", {"number": _dealer.number, "move": move})
