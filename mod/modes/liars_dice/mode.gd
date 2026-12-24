## Liar's Dice: five dice each, under a cup. You bid on what's under all of them together, call the last bidder a liar,
## or call the bid spot on. Then every cup comes up, and whoever was wrong puts the revolver to their own head: there's a
## live in it. If it was spot on, everyone else does. Last one alive wins the round.
##
## To the game a hand is a load of a single live: it asks for one, deal() plays the hand instead, and the host has the
## loser fire. With more than one to pay, the next load is the next one's. So the charges, dying, coming back and
## winning are all the game's own.
##
## The host has the only item_round.gd, with everyone's dice. A player's machine gets its own dice and the events, and
## nothing else (rules/item_seen.gd). Packets, on session.gd's tell() and ask():
##   "hand"     with {mine: their dice, lies: how the dice lie, items: what everyone has now, given: which of those are
##              new}, and the others hand_mode.gd has. What an item shows someone is their "secret" with its event.
##   "pay"      to everyone: {socket}: the gun turns to them
##   "peek"     to everyone: {socket, on}: they're looking under their cup. What's there stays with them.
##   "peek"     to the host: {number, on}
extends "../../sdk/gun/hand_mode.gd"

const Bids = preload("rules/bids.gd")
const Hand = preload("rules/hand.gd")
const Round = preload("rules/item_round.gd")
const Seen = preload("rules/item_seen.gd")
const Bot = preload("rules/item_bot.gd")
const Items = preload("items/catalog.gd")
const Cups = preload("table/cups.gd")
const DiceScreen = preload("ui/screen.gd")
const Looks = preload("../../sdk/gun/revolver/looks.gd")

const INFO := {
	"id": "liars_dice", "title": "LIAR'S DICE", "everyone": true,
	"about": "Five dice each under a cup. Bid on what's under all of them, call the bluff, or call it spot on. The loser takes the live. Everyone needs the mod.",
}
## With fewer players, more charges make a round as long (docs/liars-dice.md).
const CHARGES := {2: 4, 3: 3, 4: 2}

## Seconds, for the host.
const TO_THE_GUN := 1.3  # it turns to whoever pays
const TO_THE_SHOT := 2.0 # they pick it up

const SAY := 1.0         # a bid, before anyone looks at the next one
const VOICE_LIFT := 50.0 # pixels: above your dice

const PEEK_KEY := KEY_E  # hold it; X on a controller
const NOD := -20.0       # how far your head goes down over your cup, for the others

var seen := Seen.new()
var _cups: Cups
var _looks: Looks
var _payer := -1        # host: they have the gun, or are about to
var _payers: Array = [] # host: who has to after them
var _fired := false     # host: it has gone off
var _unpaid: Array = [] # every machine: whose turn with the gun is still to come
var _call := {}         # the one being shown
var _peeking := false   # you, right now
var _bot_peeks := false # testing: your seat's bot is holding the key


func needs() -> Dictionary:
	var players: int = session.table.sockets().size() if session != null else 4
	return {"charges": CHARGES.get(players, 2), "text": "2 charges each (3 with three players, 4 with two)"}


func banner() -> Array:
	return ["FIVE DICE EACH, ONES ARE WILD", "BID HIGHER, CALL THE LIAR, OR CALL IT SPOT ON"]


func enter() -> void:
	super()
	_voice.lift = VOICE_LIFT
	seen = Seen.new(session.table.local_socket())
	_looks = Looks.new()
	_looks.session = session
	_looks.about = "FOR WHOEVER LOSES THE HAND."
	session.add_child(_looks)
	_cups = Cups.new()
	_cups.session = session
	_cups.looks = _looks
	_cups.counted.connect(func(found): _screen.show_count(found))
	_cups.shown.connect(func(): _screen.show_verdict(_call))
	session.add_child(_cups)
	_screen = DiceScreen.new()
	_screen.name_of = session.table.name_of
	_screen.place_of = _cups.my_thing
	_screen.order = _around
	_screen.chosen.connect(_choose)
	_screen.hide_all()
	session.add_child(_screen)


func leave() -> void:
	super()
	session.heads.nod = 0.0
	for n in [_cups, _screen]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(_looks):
		_looks.remove()
	_looks = null


# --- The host runs the hands -----------------------------------------------------------------------------------

## Every machine: the game wants the gun loaded. After a shot, or to begin with.
func deal() -> bool:
	_unpaid = _unpaid.filter(func(s): return session.table.props(s) != null)
	if _unpaid.is_empty(): # or it goes straight on to the next one
		session.table.intermediary().centerpiece.MoveToLoadingDock()
	if session.is_host() and (_payer < 0 or _fired):
		_go_on()
	return true


func make_dealer(sockets: Array, charges: int, first: int) -> Round:
	var round := Round.new(sockets, charges, {}, session.rng, first)
	if session.args.has("items"): # testing: only this kind
		round.kinds = [str(session.args.items)]
	return round


## Whoever still has to pay, or a new hand.
func _go_on() -> void:
	if not _keep_the_game_waiting():
		return
	_payers = _payers.filter(func(s): return session.table.props(s) != null)
	if _is_stale() or _payers.is_empty():
		_next_hand()
	else:
		_pay(_payers.pop_front())


func _next_hand() -> void:
	_payer = -1
	_payers = []
	_ready_dealer()
	var given: Array = _dealer.hand_out().events
	var shaken: Dictionary = _dealer.shake()
	if shaken.why != "":
		session.log_line("no hand: %s" % shaken.why)
		return
	var lies := randi() # not from session.rng: this one goes to everyone, and the dice came from that
	for s in session.table.sockets():
		session.tell("hand", {"event": shaken.events[0], "turn": _dealer.turn, "mine": _dealer.told(s).mine, "lies": lies,
			"items": _dealer.items, "given": given[0].given if not given.is_empty() else {}}, s)


func asked(socket: int, about: String, payload: Dictionary) -> void:
	if about == "peek" and _dealer != null and payload.get("number") is int and payload.number == _dealer.number:
		if payload.get("on") is bool and _dealer.turn >= 0 and socket in _dealer.in_play():
			session.tell("peek", {"socket": socket, "on": payload.on})
		return
	for e in _let_play(socket, _move_in(about, payload)):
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


func _is_paying() -> bool:
	return _payer >= 0 or not _payers.is_empty()


func _gun_is_out() -> bool:
	return _payer >= 0


func _count_heads() -> void:
	super()
	if _payer >= 0 and session.table.props(_payer) == null:
		_payer = -1
		if _dealer != null:
			_go_on_after(NEW_HAND)


# --- On every machine ----------------------------------------------------------------------------------------------

func receive(about: String, payload: Dictionary) -> void:
	session.dev.touch()
	match about:
		"hand":
			_hear_hand(payload)
		"events":
			for e in payload.events:
				_hear(e, int(payload.turn), payload.get("secret", {}))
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
	seen.items = payload.items
	_unpaid = []
	session.log_line("hand %d: %s to open%s" % [event.number, session.table.name_of(event.starter), ", you have %s" % [seen.mine] if session.args.has("autoplay") else ""])
	session.table.game_state().FreeLookCameraForAllUsers_Enable()
	_screen.shaking(seen)
	_cups.hand(event, seen.mine, int(payload.lies), payload.items, payload.given)
	_cups.turn_to(seen.turn)
	_cups.then(_show_turn.bind(seen.heard))
	for a in playing():
		a.on_hand(event)


func _hear(event: Dictionary, turn: int, secret: Dictionary) -> void:
	match event.type:
		"bid":
			seen.hear(event, turn)
			session.log_line("%s bids %s" % [session.table.name_of(event.player), Bids.words(event.count, event.face)])
			_cups.then(_voice.say.bind(event.player, Bids.spoken(event.count, event.face), SAY))
			_cups.turn_to(turn)
			_cups.then(_show_turn.bind(seen.heard))
			for a in playing():
				a.on_bid(event)
		"item":
			_on_item(event, secret)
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


## `secret`: what only you get to know of it.
func _on_item(event: Dictionary, secret: Dictionary) -> void:
	var lost := seen.hear_item(event, secret)
	session.log_line("%s uses the %s%s" % [session.table.name_of(event.player), Items.spec(event.item).name,
		" on %s" % session.table.name_of(event.target) if event.target != event.player else ""])
	_point(false)
	_cups.then(_screen.show_item.bind(event))
	_cups.use(event, secret)
	_cups.turn_to(seen.turn)
	_cups.then(_show_turn.bind(seen.heard))
	if lost > 0:
		_cups.then(_screen.show_lost.bind(lost))
	for a in playing():
		a.on_dice_item(event)


## You look under your cup for as long as you hold the key, and everyone can see that you do.
func _peek(on: bool) -> void:
	if on == _peeking:
		return
	_peeking = on
	_cups.peek(seen.me, on)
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
func _show_turn(heard: int) -> void:
	if seen.heard != heard or seen.turn < 0:
		return
	_screen.show_turn(seen)
	session.dev.debug_snapshots("dice_turn_%s" % ("mine" if seen.my_turn() else "theirs"), [0.9])
	_point(_screen.asking())


func _on_call(event: Dictionary) -> void:
	session.log_line("%s calls %s %s on %s: there are %d, %s to pay" % [session.table.name_of(event.caller), session.table.name_of(event.bidder),
		"a liar" if event.call == Hand.LIAR else "spot on", Bids.words(event.count, event.face), event.found,
		", ".join(event.losers.map(session.table.name_of))])
	_call = event
	_unpaid = event.losers.duplicate()
	_point(false)
	_cups.then(_screen.show_call.bind(event))
	_cups.then(_voice.say.bind(event.caller, "LIAR." if event.call == Hand.LIAR else "SPOT ON.", Cups.CALLED))
	_cups.call_out(event)
	_cups.then(func():
		for a in playing():
			a.on_call(event))


func _turn_gun_to(socket: int) -> void:
	_screen.hide_all()
	_unpaid.erase(socket)
	session.table.game_state().MAIN_active_current_turn_socket = socket
	session.table.intermediary().centerpiece.MoveToSocket(socket)
	session.dev.debug_snapshots("dice_pay_%s" % ("mine" if socket == seen.me else "theirs"), [1.0, 1.9, 2.1, 2.3, 3.6, 5.0, 6.0, 7.5])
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
	super(winner)


func tick(delta: float) -> void:
	super(delta)
	_peek(_wants_to_peek())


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
	var told: Dictionary = _dealer.told(socket)
	var item: Dictionary = _bots[socket].item(told)
	if item.is_empty() and session.args.has("items") and not told.used: # testing: as soon as they can
		item = _bots[socket].any_item(told)
	if not item.is_empty():
		await _bot_uses(socket, {"move": Round.ITEM, "item": item.item, "target": item.target})
		return # their move is for the next time
	var rigged: Dictionary = _dealer.spot_on_soon() if session.args.has("spot-on") else {} # testing
	var move: Dictionary = _bots[socket].move(told) if rigged.is_empty() else rigged
	if socket != seen.me:
		asked(socket, "move", {"number": _dealer.number, "move": move})
		return
	if session.args.has("me-liar") and not seen.standing().is_empty(): # testing: you never believe anyone
		move = {"move": Hand.LIAR}
	await session.dev.click_all(_screen.buttons_for(move)) # your own seat does it for real
	if _screen.asking():
		session.log_line("FAILED: clicking %s did nothing" % move)
		asked(socket, "move", {"number": _dealer.number, "move": move})


func _bot_uses(socket: int, move: Dictionary) -> void:
	if socket == seen.me:
		for step in 2: # the item, and then what to do with it
			await session.dev.click_all(_screen.buttons_for(move))
			session.dev.debug_snapshots("dice_picked", [0.1])
		if _screen.asking():
			session.log_line("FAILED: clicking %s did nothing" % move)
	if _dealer != null and not _dealer.told(socket).used:
		asked(socket, "move", {"number": _dealer.number, "move": move})
