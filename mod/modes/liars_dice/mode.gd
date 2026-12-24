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
##   "hand"     with {mine: their dice, lies: how the dice lie}, and the others hand_mode.gd has. What an item shows someone
##              is their "secret" with its event.
##   "pay"      to everyone: {socket}: the gun turns to them
##   "peek"     to everyone: {socket, on}: they're looking under their cup. What's there stays with them.
##   "peek"     to the host: {number, on}
##
## Items are the game's: before a hand there's the briefcase, and on your turn you click on what's in front of you. To the game
## it's the turn of whoever's turn it is here, only with the gun out of reach.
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
const ActItem = preload("../../sdk/gun/items/act_item.gd")
const Stage = preload("../../sdk/gun/items/stage.gd")
const Picker = preload("../../sdk/gun/items/picker.gd")
const ACTS := {
	"peephole": preload("items/peephole.gd"),
	"rabbits_foot": preload("items/rabbits_foot.gd"),
	"pliers": preload("items/pliers.gd"),
}

const INFO := {
	"id": "liars_dice", "title": "LIAR'S DICE", "everyone": true,
	"about": "Five dice each under a cup. Bid on what's under all of them, call the bluff, or call it spot on. The loser takes the live. Everyone needs the mod.",
}
## With fewer players, more charges make a round as long (docs/liars-dice.md).
const CHARGES := {2: 4, 3: 3, 4: 2}
## Everything of the game's that's about the gun stays out, and skipping someone's turn would be a favour. A hand only ever
## costs one charge: with a steady supply of ways to get one back a round wouldn't end.
## One item each before the first hand, and then as often as these four say, over and over: two early on and a few later is what
## a round has time for (tools/liars_dice_items_sim.gd).
const NEEDS := {
	"items": [1, 0, 0, 0],
	"without": [GameItems.HANDSAW, GameItems.MAGNIFIER, GameItems.JAMMER, GameItems.BEER, GameItems.PHONE, GameItems.INVERTER],
	"supply": {GameItems.CIGARETTES: 1},
	"text": "2 charges each (3 with three players, 4 with two), an item each before the first two hands, and another every fourth hand after that",
}

## Seconds, for the host.
const TO_THE_GUN := 1.3  # it turns to whoever pays
const TO_THE_SHOT := 2.0 # they pick it up

const SAY := 1.0         # a bid, before anyone looks at the next one
const VOICE_LIFT := 50.0 # pixels: above your dice

const PEEK_KEY := KEY_E  # hold it; X on a controller
const NOD := -20.0       # how far your head goes down over your cup, for the others

const NOBODY := -1
const NO_ANSWER := 3.0   # seconds: the host didn't have it
const BUSY := "You're still using something."

var seen := Seen.new()
var _cups: Cups
var _looks: Looks
var _payer := -1        # host: they have the gun, or are about to
var _payers: Array = [] # host: who has to after them
var _fired := false     # host: it has gone off
var _unpaid: Array = [] # every machine: whose turn with the gun is still to come
var _call := {}         # the one being shown
var _peeking := false   # you, right now
var _using := {}        # one of our items: {player, id, interaction, packet, held: they've picked it up}
var _picking := NOBODY  # who has to say whose cup that's for
var _shown := -1        # how much of what's happened you've seen (item_seen.gd's heard)
var _answered := -1     # and when you made your move
var _waiting := 0.0     # you've clicked on an item, and the host hasn't said anything yet
var _busy := false      # you're using one
var _bot_peeks := false # testing: your seat's bot is holding the key


static func new_items() -> Array:
	return Items.specs(ActItem, ACTS)


func needs() -> Dictionary:
	var players: int = session.table.sockets().size() if session != null else 4
	var out := NEEDS.duplicate()
	out["charges"] = CHARGES.get(players, 2)
	return out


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
	_screen.chosen.connect(_choose)
	_screen.to_items.connect(_go_to_items)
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
	return Round.new(sockets, charges, {}, session.rng, first)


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
	var shaken: Dictionary = _dealer.shake()
	if shaken.why != "":
		session.log_line("no hand: %s" % shaken.why)
		return
	var lies := randi() # not from session.rng: this one goes to everyone, and the dice came from that
	for s in session.table.sockets():
		session.tell("hand", {"event": shaken.events[0], "turn": _dealer.turn, "mine": _dealer.told(s).mine, "lies": lies}, s)


func asked(socket: int, about: String, payload: Dictionary) -> void:
	if about == "peek" and _dealer != null and payload.get("number") is int and payload.number == _dealer.number:
		if payload.get("on") is bool and _dealer.turn >= 0 and socket in _dealer.in_play():
			session.tell("peek", {"socket": socket, "on": payload.on})
		return
	var move := _move_in(about, payload)
	if move.is_empty():
		super(socket, about, payload)
		return
	if _picking != NOBODY:
		session.tell("refused", {"why": BUSY}, socket)
		return
	_dealer.put_right(_charges(_dealer.in_play()))
	for e in _let_play(socket, move):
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


## Not while there's someone who still has to pay for the last hand.
func deals_now() -> bool:
	return _payers.is_empty()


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
			if _picking == seen.me:
				session.hud.show_note(String(payload.why), 4.0)
				return
			_answered = -1
			_mind_your_turn()
			_screen.refuse(String(payload.why))


func _hear_hand(payload: Dictionary) -> void:
	var event: Dictionary = payload.event
	seen.me = session.table.local_socket()
	seen.hear(event, int(payload.turn), payload.mine)
	_unpaid = []
	_pass_turn()
	session.log_line("hand %d: %s to open%s" % [event.number, session.table.name_of(event.starter), ", you have %s" % [seen.mine] if session.args.has("autoplay") else ""])
	session.table.game_state().FreeLookCameraForAllUsers_Enable()
	_screen.shaking(seen)
	_cups.hand(event, seen.mine, int(payload.lies))
	_cups.turn_to(seen.turn)
	_cups.then(_show_turn.bind(seen.heard))
	for a in playing():
		a.on_hand(event)


func _hear(event: Dictionary, turn: int, secret: Dictionary) -> void:
	match event.type:
		"bid":
			seen.hear(event, turn)
			_pass_turn()
			session.log_line("%s bids %s" % [session.table.name_of(event.player), Bids.words(event.count, event.face)])
			_cups.then(_voice.say.bind(event.player, Bids.spoken(event.count, event.face), SAY))
			_cups.turn_to(turn)
			_cups.then(_show_turn.bind(seen.heard))
			for a in playing():
				a.on_bid(event)
		"dice_item":
			_on_item(event, secret)
		"call":
			seen.hear(event, turn)
			_pass_turn()
			_on_call(event)
		"left":
			seen.hear(event, turn)
			_pass_turn()
			_picked()
			_cups.remove(event.player)
			_cups.then(_put_down.bind(_using))
			_mind_your_turn()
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
	_picked()
	_mind_your_turn()
	var item := _using
	_cups.then(_screen.show_item.bind(event))
	_cups.use(event, secret, _act_of(event.item), func(): return item.get("held", true))
	_cups.then(_put_down.bind(item))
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
	if seen.mine.is_empty() or seen.turn < 0 or _cups.busy() or _is_using(seen.me) or session.menu_open() or session.table.menu_open():
		return false
	return _bot_peeks or Input.is_physical_key_pressed(PEEK_KEY) or Input.get_connected_joypads().any(func(j): return Input.is_joy_button_pressed(j, JOY_BUTTON_X))


func _choose(move: Dictionary) -> void:
	_answered = seen.heard
	_mind_your_turn()
	session.ask("move", {"number": seen.number, "move": move})


## Unless more has happened since.
func _show_turn(heard: int) -> void:
	if seen.heard != heard or seen.turn < 0:
		return
	_shown = heard
	_screen.show_turn(seen)
	session.dev.debug_snapshots("dice_turn_%s" % ("mine" if seen.my_turn() else "theirs"), [0.9])
	_mind_your_turn()


## The game goes by this when someone clicks on an item, and so does its host.
func _pass_turn() -> void:
	for p in session.table.all_props():
		p.has_turn = int(p.socket_number) == seen.turn
	if seen.turn >= 0:
		session.table.game_state().MAIN_active_current_turn_socket = seen.turn


func _is_using(socket: int) -> bool:
	var p = session.table.props(socket)
	return p != null and bool(p.is_interacting_with_item)


## Can you make your move, or click on something of yours? The row at the bottom is there, and the pointer.
func _mind_your_turn() -> void:
	var busy := _is_using(seen.me)
	var free := seen.my_turn() and _shown == seen.heard and _answered != seen.heard and _waiting <= 0.0 and not busy
	if busy != _busy: # the game has done as it likes with the pointer meanwhile
		_busy = busy
		_waiting = 0.0
		_pointer = not free
	_point(free)
	if free and not _screen.asking():
		_screen.ask()
	elif not free and _screen.asking():
		_screen.rest()


## And your items, but never the gun.
func _point(on: bool) -> void:
	if on == _pointer:
		return
	super(on)
	var p = session.table.props(session.table.local_socket())
	if p != null:
		p.permissions.SetItemPermissions(on)
		p.permissions.SetPermission_Shotgun(false)
		p.SetTurnControllerPrompts(false)


## With a controller: the game's own buttons, one for each place on the table.
func _go_to_items(on: bool) -> void:
	var p = session.table.props(seen.me)
	p.SetTurnControllerPrompts(on)
	if not on:
		session.get_viewport().gui_release_focus()
		p.mouse_raycast.StopRaycastOverride()
		return
	var gun = p.bp_turn.get_node_or_null("c button shotgun")
	if gun != null:
		gun.hide()
	for i in p.user_inventory_instance_array.size():
		var button = p.bp_turn.get_node_or_null("c button inventory grid %d" % i)
		if button != null and p.user_inventory_instance_array[i] != null:
			button.grab_focus()
			return


# --- Items ------------------------------------------------------------------------------------------------------------

## Nobody's cup is any use for it now.
func rule_out(socket: int, invalid: Array) -> bool:
	var out := Items.ids().filter(func(id): return id < invalid.size() and not invalid[id] and Items.open_to(id, socket, seen.dice, seen.standing()).is_empty())
	for id in out:
		invalid[id] = true
	return not out.is_empty()


## Host: with two left it makes no difference which way around it goes.
func is_out_of(id: int) -> bool:
	return super(id) or (id == GameItems.REMOTE and session.table.all_props().filter(func(p): return int(p.health_current) > 0).size() < 3)


func mark_request(packet: Dictionary) -> void:
	if packet.get("packet alias", "") == "interact with item request" and packet.sent_from_socket == seen.me:
		_waiting = NO_ANSWER
	super(packet)


## Host: the game has checked nothing yet. Its own turns can't get ahead of ours, and nobody can use what's ruled out.
func begin_request(packet: Dictionary) -> bool:
	if session.is_host() and packet.get("packet alias", "") == "interact with item request":
		var who = packet.get("sent_from_socket")
		var id = packet.get("item_id")
		if not who is int or not id is int or _dealer == null or _dealer.turn != who or _picking != NOBODY \
				or (id in Items.ids() and Items.open_to(id, who, seen.dice, seen.standing()).is_empty()):
			return false
	return super(packet)


## No item ends a turn: you still have to say something.
func stamp(packet: Dictionary) -> void:
	super(packet)
	if session.is_host() and packet.get("packet alias", "") == "interact with item":
		packet.ending_turn_after_item_use = false


func item_used(props, packet: Dictionary) -> void:
	super(props, packet)
	if session.is_host() and int(packet.item_id) == GameItems.REMOTE:
		_dealer.turn_back()


## Whose cup it's for is known right away, or once they've picked one.
func use_item(interaction: Node, id: int, packet: Dictionary) -> void:
	var user := int(packet.socket_number)
	var item := {"player": user, "id": id, "interaction": interaction, "packet": packet, "held": false}
	_using = item
	if Items.needs_target(id):
		_picking = user
	elif session.is_host():
		_use_at(user, id, user)
	await Stage.until_picked_up(interaction, id)
	item.held = true
	if _picking == user and user == seen.me and is_same(_using, item):
		Picker.open(session, interaction.properties, Items.spec(id).picks, Items.open_to(id, user, seen.dice, seen.standing()))


func picking() -> int:
	return _picking


## Host: whose cup it's for. Anything that won't do, and it waits for a better answer.
func pick(socket: int, who: int) -> void:
	if session.is_host() and _dealer != null and socket == _picking:
		_use_at(socket, _using.id, who)


func _use_at(socket: int, id: int, target: int) -> void:
	var done: Dictionary = _dealer.use(socket, id, target)
	if done.why == "":
		_tell_events(done.events, done.secrets)
	else:
		session.tell("refused", {"why": done.why}, socket)


## That's settled, or it doesn't matter any more.
func _picked() -> void:
	_picking = NOBODY
	if is_instance_valid(picker):
		picker.close()


## Someone was about to take an item with adrenaline when their hand got called off. Unless they're up again now, the game would
## wait for that forever.
func _stop_stealing() -> void:
	for p in session.table.all_props():
		if not p.is_stealing_item or seen.turn in [NOBODY, int(p.socket_number)]:
			continue
		p.is_stealing_item = false
		p.is_on_secondary_interaction = false
		p.is_interacting_with_item = false
		if p.is_active:
			p.cam.BeginLerp("home")
			p.SetAdrenalineControllerPrompts(false)
			p.permissions.SetMainPermission(false)


func _act_of(id: int):
	for item in ItemInstaller.of(session).items:
		if item.id == id:
			return item.act
	return null


## They're done with it. The game waits for us to say so.
func _put_down(item: Dictionary) -> void:
	if item.is_empty() or item.has("done"):
		return
	item["done"] = true
	if is_instance_valid(item.interaction):
		item.interaction.EndItemInteraction(item.packet)
	if is_same(_using, item):
		_using = {}


func _on_call(event: Dictionary) -> void:
	session.log_line("%s calls %s %s on %s: there are %d, %s to pay" % [session.table.name_of(event.caller), session.table.name_of(event.bidder),
		"a liar" if event.call == Hand.LIAR else "spot on", Bids.words(event.count, event.face), event.found,
		", ".join(event.losers.map(session.table.name_of))])
	_call = event
	_unpaid = event.losers.duplicate()
	_mind_your_turn()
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
	_picked()
	_using = {}
	super(winner)


func tick(delta: float) -> void:
	super(delta)
	_peek(_wants_to_peek())
	_waiting = maxf(_waiting - delta, 0.0)
	_stop_stealing()
	_mind_your_turn()


# --- Bots (testing) ----------------------------------------------------------------------------------------------------

func bot_turn() -> int:
	var ready: bool = _dealer != null and seen.number == _dealer.number and _dealer.turn >= 0 and not _cups.busy() and not _is_using(_dealer.turn)
	return _dealer.turn if ready else NOBODYS_TURN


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


func _bot(socket: int, rng: RandomNumberGenerator) -> Bot:
	if not _bots.has(socket):
		_bots[socket] = Bot.new(Bot.STYLES.keys()[socket % Bot.STYLES.size()], rng)
	return _bots[socket]


func bot_item(socket: int, rng: RandomNumberGenerator) -> Dictionary:
	var there: Array = session.table.game_state().MAIN_inventory_by_socket[socket].filter(func(slot): return slot != {}).map(func(slot): return int(slot.item_id))
	var told: Dictionary = _dealer.told(socket)
	return _bot(socket, rng).any_item(told, there) if session.args.has("new-items") else _bot(socket, rng).item(told, there)


func play_bot(socket: int, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.5 or session.args.has("shots"):
		await _bot_peek(socket, rng.randf_range(0.9, 1.7))
		if bot_turn() != socket: # someone left
			return
	var told: Dictionary = _dealer.told(socket)
	var rigged: Dictionary = _dealer.spot_on_soon() if session.args.has("spot-on") else {} # testing
	var move: Dictionary = _bot(socket, rng).move(told) if rigged.is_empty() else rigged
	if socket != seen.me:
		asked(socket, "move", {"number": _dealer.number, "move": move})
		return
	if session.args.has("me-liar") and not seen.standing().is_empty(): # testing: you never believe anyone
		move = {"move": Hand.LIAR}
	await session.dev.click_all(_screen.buttons_for(move)) # your own seat does it for real
	if _screen.asking():
		session.log_line("FAILED: clicking %s did nothing" % move)
		asked(socket, "move", {"number": _dealer.number, "move": move})
