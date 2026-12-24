## Liar's Deck: five cards each, and a rank the hand is about. You play one to three face down as if they were all that,
## until someone calls the last one a liar. Then they're turned over, and whoever was wrong pulls the trigger of their own
## revolver on themselves: one live in six chambers, and it isn't spun again until it's gone off. Chaos and Master put the
## guns on other people. Last one alive wins the round.
##
## Every shot here is ours (sdk/gun/volley.gd), because more than one can go off at once. The game only hears that the
## turn's over, and who's won. What the host has and what goes over the wire is hand_mode.gd's; "hand" also has
## {mine: their cards}. How many cards, and which places in the hand they came from, is all anyone hears of a play.
extends "../../sdk/gun/hand_mode.gd"

const Cards = preload("rules/cards.gd")
const Round = preload("rules/round.gd")
const Seen = preload("rules/seen.gd")
const Bot = preload("rules/bot.gd")
const Felt = preload("table/felt.gd")
const DeckScreen = preload("ui/screen.gd")
const Looks = preload("../../sdk/gun/revolver/looks.gd")
const Volley = preload("../../sdk/gun/volley.gd")
const Table = preload("../../sdk/table.gd")
const Heads = preload("../../sdk/heads.gd")

const INFO := {
	"id": "liars_deck", "title": "LIAR'S DECK", "everyone": true,
	"about": "Five cards and a revolver each. Play what the table asks for, or lie. Get caught, or call it wrong, and you pull your own trigger. Everyone needs the mod.",
}
const VOICE_LIFT := 10.0 # pixels: above your cards
const SEATS := ["self", "left", "forward", "right"]

var seen := Seen.new()
var _felt: Felt
var _looks: Looks
var _call := {}        # the one being shown
var _firing := false   # host: the shots are on everyone's screen, and the turn isn't over yet


func needs() -> Dictionary:
	return {"charges": 1, "text": "1 charge each"}


func banner() -> Array:
	return ["A REVOLVER EACH, ONE LIVE IN SIX", "PLAY WHAT THE TABLE ASKS FOR, OR LIE ABOUT IT"]


func enter() -> void:
	super()
	_voice.lift = VOICE_LIFT
	seen = Seen.new(session.table.local_socket())
	_looks = Looks.new()
	_looks.session = session
	_looks.each_their_own = true
	session.add_child(_looks)
	_felt = Felt.new()
	_felt.session = session
	_felt.looks = _looks
	_felt.voice = _voice
	_felt.shown.connect(func(): _screen.show_verdict(_call))
	session.add_child(_felt)
	_screen = DeckScreen.new(session.path(Felt.Fan.MODEL))
	_felt.asked.connect(_screen.show_table)
	_screen.name_of = session.table.name_of
	_screen.order = _around
	_screen.chosen.connect(_choose)
	_screen.picked.connect(func(card): _felt.my_fan().choose(card))
	_screen.pointed.connect(func(card): _felt.my_fan().point_to(card))
	_screen.looked.connect(_aim_at)
	_screen.hide_all()
	session.add_child(_screen)


func leave() -> void:
	super()
	for n in [_felt, _screen]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(_looks):
		_looks.remove()
	_looks = null


# --- The host runs the hands -----------------------------------------------------------------------------------------

## Every machine: the game wants the gun loaded. After a turn, or to begin with.
func deal() -> bool:
	if session.is_host():
		_firing = false
		_go_on()
	return true


func make_dealer(sockets: Array, charges: int, first: int) -> Round:
	return Round.new(sockets, charges, session.rng, first)


func _go_on() -> void:
	if not _keep_the_game_waiting():
		return
	_ready_dealer()
	if session.args.has("clicks") and _dealer.number == 0: # testing: guns that have been used
		_dealer.guns.wear(int(session.args.clicks))
	var dealt: Dictionary = _dealer.deal()
	if session.args.has("live"): # testing: every one of them goes off
		_dealer.guns.rig()
	if dealt.why != "":
		session.log_line("no hand: %s" % dealt.why)
		return
	for s in session.table.sockets():
		session.tell("hand", {"event": dealt.events[0], "turn": _dealer.turn, "mine": _dealer.told(s).mine}, s)


func asked(socket: int, about: String, payload: Dictionary) -> void:
	_see_to(_let_play(socket, _move_in(about, payload)))


## What comes after these, once everyone's seen them.
func _see_to(events: Array) -> void:
	for e in events:
		if e.type == "call" and not e.aiming:
			session.later(Felt.seconds_of_call(e), _pull.bind(_dealer.number, e.shooters[0]))
		elif e.type == "shots":
			_firing = true
			session.later(Felt.seconds_of_shots(e), _end_turn.bind(_dealer.number))


func _pull(number: int, socket: int) -> void:
	if _dealer == null or _dealer.number != number:
		return
	var done: Dictionary = _dealer.pull(socket)
	if done.why == "": # or they've left
		_tell_events(done.events)
		_see_to(done.events)


## To the game it was one turn, whoever shot whom.
func _end_turn(number: int) -> void:
	if _dealer == null or _dealer.number != number or not session.table.in_match():
		return
	_firing = false
	if session.table.game_state().MAIN_running_win_routine: # someone left, and that decided it
		return
	var winner := -1 # nobody yet
	if _dealer.is_over():
		winner = _dealer.in_play()[0] if not _dealer.in_play().is_empty() else Volley.NOBODY
	var whose: int = _dealer.starter
	if session.table.props(whose) == null: # the game has to find them
		whose = session.table.sockets()[0]
	session.table.intermediary().roundManager.UserEndTurn_Packet(whose, true, true, winner)


func _is_paying() -> bool:
	return _firing


func _gun_is_out() -> bool:
	return _firing


# --- On every machine --------------------------------------------------------------------------------------------------

func receive(about: String, payload: Dictionary) -> void:
	session.dev.touch()
	match about:
		"hand":
			_hear_hand(payload)
		"events":
			for e in payload.events:
				_hear(e, int(payload.turn))
		"refused":
			_screen.refuse(String(payload.why))
			_point(_screen.asking())


func _hear_hand(payload: Dictionary) -> void:
	var event: Dictionary = payload.event
	seen.me = session.table.local_socket()
	seen.hear(event, int(payload.turn), payload.mine)
	session.log_line("hand %d, %s: %s to open%s" % [event.number, Cards.title(event.rank, 2), session.table.name_of(event.starter),
		", you have %s" % [seen.mine.map(func(c): return Cards.title(c))] if session.args.has("autoplay") else ""])
	session.table.game_state().FreeLookCameraForAllUsers_Enable()
	if event.number == 1:
		_felt.unload_all(event.cards.keys())
	_screen.dealing(seen)
	_felt.hand(event, seen.mine)
	_felt.turn_to(seen.turn)
	_felt.then(_show_turn.bind(seen.number, 0))
	for a in playing():
		a.on_hand(event)


func _hear(event: Dictionary, turn: int) -> void:
	seen.hear(event, turn)
	match event.type:
		"play":
			var claim := Cards.claim(event.count, seen.rank)
			session.log_line("%s: %s" % [session.table.name_of(event.player), claim])
			_felt.then(_screen.show_claim.bind(event.player, event.count))
			_felt.play(event, claim + ".", seen.number * 100 + seen.plays.size())
			_felt.turn_to(turn)
			_felt.then(_show_turn.bind(seen.number, seen.plays.size()))
			for a in playing():
				a.on_play(event)
		"call":
			_on_call(event)
		"aimed":
			_felt.then(_show_aiming.bind(seen.number))
		"shots":
			_on_shots(event)
		"left":
			_felt.remove(event.player)
			if event.called_off:
				_point(false)
				_screen.hide_all()
				_felt.clear()
				session.hud.show_note("%s left. This hand doesn't count." % session.table.name_of(event.player).capitalize(), 5.0)
			for a in playing():
				a.on_left(event)


func _choose(move: Dictionary) -> void:
	_point(false)
	session.ask("move", {"number": seen.number, "move": move})


## Unless more has happened since.
func _show_turn(number: int, plays: int) -> void:
	if seen.number != number or seen.plays.size() != plays or seen.turn < 0:
		return
	_screen.fan = _felt.my_fan()
	_felt.your_turn(seen.my_turn())
	_screen.show_turn(seen)
	session.dev.debug_snapshots("deck_turn_%s" % ("mine" if seen.my_turn() else "theirs"), [0.9, 2.2])
	_point(_screen.asking())


func _on_call(event: Dictionary) -> void:
	session.log_line("%s calls %s a liar: %s, %s" % [session.table.name_of(event.caller), session.table.name_of(event.player),
		", ".join(event.cards.map(func(c): return Cards.title(c))), event.verdict])
	_call = event
	_point(false)
	_felt.then(_screen.show_call)
	_felt.call_out(event, "LIAR.")
	_felt.then(func():
		for a in playing():
			a.on_call(event))
	if event.aiming:
		_felt.draw_guns(event.shooters)
		_felt.then(_show_aiming.bind(seen.number))


## Someone has yet to pick who to shoot.
func _show_aiming(number: int) -> void:
	if seen.number != number or seen.aiming.is_empty():
		return
	_screen.show_aiming(seen)
	_point(_screen.asking())


## You're about to shoot them: you look at them, and so does your revolver.
func _aim_at(socket: int) -> void:
	_felt.look_at_them(socket)
	var gun = _looks.own(seen.me)
	var them = session.table.props(socket)
	if gun != null and them != null:
		gun.point_at(Table.seat_of(them) * Heads.HEAD)


func _on_shots(event: Dictionary) -> void:
	for s in event.shots:
		session.log_line("%s shoots %s at 1 in %d: %s" % [session.table.name_of(s.shooter),
			session.table.name_of(s.target) if s.target != s.shooter else "themselves", s.one_in, "live" if s.live else "click"])
	for a in playing():
		a.on_shots(event)
	_point(false)
	_felt.then(_screen.show_nothing)
	_felt.fire(event)


func round_won(winner: int) -> void:
	seen.over()
	_felt.clear()
	super(winner)


## You first, and then around the table from your left.
func _around(sockets: Array) -> Array:
	var rounds = session.table.intermediary().roundManager
	var out := sockets.duplicate()
	out.sort_custom(func(a, b): return SEATS.find(rounds.GetDirection(seen.me, a)) < SEATS.find(rounds.GetDirection(seen.me, b)))
	return out


# --- Bots (testing) ------------------------------------------------------------------------------------------------------

func bot_turn() -> int:
	if _dealer == null or seen.number != _dealer.number or _felt.busy():
		return -1
	return _dealer.aiming[0] if not _dealer.aiming.is_empty() else _dealer.turn


func play_bot(socket: int, rng: RandomNumberGenerator) -> void:
	if not _bots.has(socket):
		_bots[socket] = Bot.new(Bot.STYLES.keys()[socket % Bot.STYLES.size()], rng)
	var move: Dictionary = _bots[socket].move(_dealer.told(socket))
	if session.args.has("rig") and _dealer.aiming.is_empty(): # testing
		move = _dealer.rigged(Cards.NAMES.find_key(session.args.rig), int(session.args.get("many", 1)))
	elif session.args.has("ring"): # everyone the next one
		move.at = _dealer.in_play()[(_dealer.in_play().find(socket) + 1) % _dealer.in_play().size()]
	if socket != seen.me or session.args.has("many"): # your screen doesn't know what's up your sleeve
		asked(socket, "move", {"number": _dealer.number, "move": move})
		return
	if move.move == Round.Hand.PLAY:
		for card in move.cards:
			await session.dev.click_at(_felt.where_on_screen(card))
	await session.dev.click_all(_screen.buttons_for(move)) # your own seat does it for real
	if _screen.asking():
		session.log_line("FAILED: clicking %s did nothing" % move)
		asked(socket, "move", {"number": _dealer.number, "move": move})
