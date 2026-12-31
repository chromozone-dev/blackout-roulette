extends "res://tests/hand_match.gd"
## Liar's Deck between machines.

const Felt = preload("res://mod/modes/liars_deck/table/felt.gd")
const Cards = preload("res://mod/modes/liars_deck/rules/cards.gd")
const Hand = preload("res://mod/modes/liars_deck/rules/hand.gd")
const Volley = preload("res://mod/sdk/gun/volley.gd")

const LIAR := {"move": "liar"}


class Mine:
	extends Node
	var chosen := []
	var pointed := -1
	func choose(card: int) -> void:
		if card in chosen:
			chosen.erase(card)
		else:
			chosen.append(card)
	func point_to(card: int) -> void: pointed = card


## Everything's shown at once, and a live is what it is.
class QuickFelt:
	extends Felt
	var shows := []
	var fan := Mine.new()
	func _init() -> void: add_child(fan)
	func _process(_delta: float) -> void: pass
	func hand(event: Dictionary, mine: Array) -> void:
		shows.append(["hand", event, mine])
		asked.emit(event.rank)
	func play(event: Dictionary, line: String, _seed: int) -> void: shows.append(["play", event, line])
	func call_out(event: Dictionary, line: String) -> void:
		shows.append(["call", event, line])
		shown.emit()
	func draw_guns(sockets: Array) -> void: shows.append(["guns", sockets])
	func fire(event: Dictionary) -> void:
		shows.append(["fire", event.shots])
		var hit := {}
		for s in event.shots:
			if s.live:
				hit[s.target] = true
		for s in hit:
			session.table.players[s].health_current -= 1
	func clear() -> void: shows.append(["clear"])
	func turn_to(_socket: int) -> void: pass
	func remove(socket: int) -> void: shows.append(["remove", socket])
	func look_at_them(_socket: int) -> void: pass
	func my_fan(): return fan
	func then(what: Callable) -> void: what.call()


## One that hasn't got round to anything yet: the host's clock doesn't wait for it.
class SlowFelt:
	extends QuickFelt
	var waiting: Array[Callable] = []
	func then(what: Callable) -> void: waiting.append(what)
	func fire(event: Dictionary) -> void: waiting.append(_fire_now.bind(event))
	func _fire_now(event: Dictionary) -> void: super.fire(event)
	func catch_up() -> void:
		while not waiting.is_empty():
			waiting.pop_front().call()


class Ears:
	extends "res://mod/modes/liars_deck/adapter.gd"
	var heard := []
	func on_play(_e: Dictionary) -> void: heard.append("play")
	func on_call(_e: Dictionary) -> void: heard.append("call")
	func on_shots(_e: Dictionary) -> void: heard.append("shots")


class On:
	extends RefCounted
	var on := true


## A match, and the first hand's dealt unless you say otherwise.
func match_of(charges := 1, dealt := true) -> Array:
	var seats := seats_in("liars_deck", charges)
	for s in seats:
		var felt := QuickFelt.new()
		felt.session = s
		felt.shown.connect(func(): s.mode._screen.show_verdict(s.mode._call))
		felt.asked.connect(s.mode._screen.show_table)
		swap(s, "_felt", felt)
		s.mode.seen.me = s.table.local_socket()
		s.wire.clear()
	if dealt:
		deal(seats)
	return seats


## What the game does on every machine when it wants the gun loaded.
func deal(seats: Array) -> void:
	for i in [1, 0]: # the host's answer has to reach a client who's ready for it
		seats[i].mode.deal()


func cards(which: Array) -> Dictionary:
	return {"move": "play", "cards": which}


## Exactly these, whatever was dealt: a random hand can have one that's only played on its own.
func give(seats: Array, socket: int, hand: Array) -> void:
	seats[0].mode._dealer._hand._hands[socket] = hand.duplicate()
	if socket < 2:
		seats[socket].mode.seen.mine = hand.duplicate()


## The next one plays this, and it's called.
func caught_with(seats: Array, card: int) -> void:
	var dealer = seats[0].mode._dealer
	dealer._hand.slip(dealer.turn, card)
	play(seats, cards([0]))
	play(seats, LIAR)


## Any that isn't what the hand's about, or is.
func some_card(seats: Array, right: bool) -> int:
	var rank: int = seats[0].mode._dealer._hand.rank
	return rank if right else Cards.RANKS.filter(func(r): return r != rank)[0]


## This player's next pull: live or not.
func set_gun(seats: Array, socket: int, live: bool) -> void:
	var guns = seats[0].mode._dealer.guns
	guns._live_at[socket] = guns.clicks[socket] if live else 5


func shows(seat, what: String) -> Array:
	return seat.mode._felt.shows.filter(func(s): return s[0] == what)


func ended(seats: Array) -> Array:
	return seats[0].table.game.roundManager.ended


## In the corner of everyone's screen, until the guns come up.
func test_whose_table_it_is_and_the_last_claim() -> void:
	var seats := match_of()
	var dealer = seats[0].mode._dealer
	var corners := seats.map(func(s): return s.mode._screen._corner)
	var says := func(corner) -> Array: return [corner._words.who.text, corner._words.claim.text]
	for corner in corners:
		ok(corner.visible, "from the deal")
		eq(corner._pictures.size(), Cards.NAMES.size() + 1, "every card has a picture, and so does the back")
		eq(corner.shown(), corner.BACK, "it's turned over")
		corner._process(corner.TURN)
		eq(corner.shown(), Cards.NAMES[dealer._hand.rank])
		eq(corner._words.table.text, "%s'S TABLE" % Cards.title(dealer._hand.rank))
		eq(says.call(corner), [corner.NOTHING, ""])
	var liar: int = dealer.turn
	give(seats, liar, [some_card(seats, false), Cards.JOKER, Cards.JOKER, Cards.JOKER, Cards.JOKER])
	play(seats, cards([0, 1]))
	for i in 2:
		eq(says.call(corners[i]), ["YOU CLAIM" if i == liar else "P%d CLAIMS" % liar, Cards.claim(2, dealer._hand.rank)], "not what it was")
	set_gun(seats, liar, false)
	var turned_over := []
	for i in 2:
		seats[i].mode._felt.shown.connect(func(): turned_over.append(corners[i].visible))
	play(seats, LIAR)
	eq(turned_over, [true, true], "you see what they said next to what it was")
	ok(not corners.any(func(c): return c.visible), "and then it's about the gun")


func test_you_only_ever_get_your_own_cards() -> void:
	var seats := match_of()
	var host = seats[0].mode
	for i in 2:
		eq(seats[i].mode.seen.mine, host._dealer.told(i).mine, "player %d has their cards" % i)
	eq(seats[1].mode.seen.mine.size(), 5)
	eq(seats[0].wire.size(), 1, "the client got one packet: not the one for player 2")
	give(seats, 0, [Cards.ACE, Cards.KING, Cards.QUEEN, Cards.JOKER, Cards.ACE])
	play(seats, cards([0, 3]))
	play(seats, cards([1]))
	eq(seats[1].mode.seen.mine, host._dealer.told(1).mine, "what's left of them, after playing one")
	eq(shows(seats[1], "play").map(func(s): return [s[1].player, s[1].which, s[1].left]), [[0, [0, 3], 3], [1, [1], 4]])
	eq(shows(seats[1], "play")[0][2], "TWO %s." % Cards.title(host._dealer._hand.rank, 2), "and that's what they say")
	for packet in seats[0].wire.slice(1):
		for event in packet.payload.events:
			eq(event.keys(), ["type", "player", "count", "which", "left"], "how many, and not what")
	done(seats)


func test_a_lie_from_the_play_to_the_next_hand() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	ok(h.table.players[0].cursor.on and not c.table.players[1].cursor.on, "whoever's up has the pointer")
	set_gun(seats, 0, false)
	caught_with(seats, some_card(seats, false))
	var call: Dictionary = shows(c, "call")[0][1]
	eq([call.caller, call.player, call.verdict, call.shooters], [1, 0, Hand.LIE, [0]])
	eq(shows(c, "call")[0][2], "LIAR.")
	ok(c.mode._screen._verdict.text.begins_with("IT WAS A LIE. P0 PULLS THE TRIGGER ON THEMSELVES"), c.mode._screen._verdict.text)
	for s in seats:
		eq(shows(s, "fire"), [["fire", [{"shooter": 0, "target": 0, "live": false, "one_in": 6}]]], "the same shot on both")
	eq(ended(seats), [[0, -1]], "the game hears the turn's over, and nobody's won")
	eq(ended([c]), [], "from the host only")
	eq(h.table.game.said, [], "and nothing about a shot")
	deal(seats)
	eq([h.mode._dealer.number, c.mode.seen.number, c.mode.seen.turn], [2, 2, 0], "whoever paid opens the next one")
	eq(c.mode.seen.clicks[0], 1, "and their gun's had one")
	done(seats)


## Or the pot's gone before anyone's been told to drink it.
func test_mutations_hear_the_call_before_the_shots() -> void:
	var seats := match_of()
	for s in seats:
		var felt := SlowFelt.new()
		felt.session = s
		swap(s, "_felt", felt)
		var ears := Ears.new()
		ears.mutation = On.new()
		s.mode.adapters.append(ears)
	caught_with(seats, some_card(seats, false))
	for s in seats:
		s.mode._felt.catch_up()
		eq(s.mode.adapters[-1].heard, ["play", "call", "shots"])
	done(seats)


func test_a_wrong_call_and_a_live() -> void:
	var seats := match_of()
	set_gun(seats, 1, true)
	caught_with(seats, some_card(seats, true))
	eq(shows(seats[0], "fire")[0][1], [{"shooter": 1, "target": 1, "live": true, "one_in": 6}], "it was true, so whoever called it pays")
	eq(seats[0].mode._dealer.in_play(), [0, 2], "one charge each: they're out")
	eq(ended(seats), [[1, -1]])
	deal(seats)
	eq(seats[1].mode.seen.cards, {0: 5, 2: 5}, "the others play on")
	eq([seats[1].mode.seen.mine, seats[1].mode.seen.turn], [[], 2], "and they watch")
	set_gun(seats, 2, true)
	caught_with(seats, some_card(seats, false))
	eq(ended(seats)[-1], [2, 0], "the last one alive has won")
	done(seats)


func test_the_master_picks() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	set_gun(seats, 0, true)
	caught_with(seats, Cards.MASTER)
	eq([h.mode.seen.aiming, c.mode.seen.aiming], [[0], [0]], "whoever had it shoots")
	eq(shows(c, "guns"), [["guns", [0]]])
	eq(shows(c, "fire"), [], "nobody yet")
	ok(h.mode._screen.asking() and h.table.players[0].cursor.on, "they get to pick")
	ok(not c.mode._screen.asking(), "nobody else")
	eq(c.mode._screen._hint.text, "WAITING FOR P0")
	from(seats, 1, {"move": "aim", "at": 2})
	from(seats, 0, {"move": "aim", "at": 0})
	from(seats, 0, {"move": "aim", "at": 7})
	eq(h.mode._dealer.aiming, [0], "not anyone else's shot, not at yourself, not at nobody")
	ok(h.mode._screen.asking(), "and you can pick again")
	h.mode._screen._look(2)
	h.mode._screen._choose_fire()
	eq(shows(c, "fire")[0][1], [{"shooter": 0, "target": 2, "live": true, "one_in": 6}])
	eq(ended(seats), [[1, -1]])
	deal(seats)
	eq(c.mode.seen.turn, 1, "nobody was wrong: whoever called opens")
	done(seats)


func test_chaos_is_all_at_once_and_nobody_knows_before() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	for s in 3:
		set_gun(seats, s, s != 1)
	caught_with(seats, Cards.CHAOS)
	eq(c.mode.seen.aiming, [1, 2, 0], "everyone does")
	ok(h.mode._screen.asking() and c.mode._screen.asking())
	h.wire.clear()
	from(seats, 0, {"move": "aim", "at": 2})
	from(seats, 2, {"move": "aim", "at": 0})
	eq(h.wire.map(func(p): return p.payload.events), [[{"type": "aimed", "player": 0}], [{"type": "aimed", "player": 2}]], "that they've picked, and not who")
	from(seats, 0, {"move": "aim", "at": 1})
	eq(h.mode._dealer._aims[0], 2, "no changing your mind")
	ok(c.mode._screen.asking(), "still yours to pick, whatever the others do")
	from(seats, 1, {"move": "aim", "at": 0})
	var shots: Array = shows(c, "fire")[0][1]
	eq(shots.map(func(s): return [s.shooter, s.target, s.live]), [[0, 2, true], [2, 0, true], [1, 0, false]])
	eq(shows(h, "fire")[0][1], shots)
	eq(ended(seats), [[1, 1]], "two at once, and one left")
	done(seats)


func test_nobody_left() -> void:
	var seats := match_of()
	for s in 3:
		set_gun(seats, s, true)
	caught_with(seats, Cards.CHAOS)
	for s in 3:
		from(seats, s, {"move": "aim", "at": (s + 1) % 3})
	eq(seats[0].mode._dealer.in_play(), [])
	eq(ended(seats), [[1, Volley.NOBODY]], "the game's told it's over, and that nobody won")
	done(seats)


func test_the_host_believes_nobody() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	c.ask("move", {"number": 1, "move": cards([0])})
	eq(h.mode._dealer.told(0).plays, [], "not their turn")
	ok("refused" in h.wire.map(func(p): return p.about), "and they hear it won't do")
	play(seats, cards([0]))
	for bad in [{}, {"move": 5}, {"move": "play"}, {"move": "aim", "at": 0}, cards([]), cards([0, 0]), cards([0, 1, 2, 3]), cards([9]), cards(["0"]), {"move": "play", "cards": 1}]:
		c.ask("move", {"number": 1, "move": bad})
	for bad in [{}, {"number": 1}, {"number": "1", "move": LIAR}, {"number": 1, "move": "liar"}, {"number": 0, "move": LIAR}]:
		c.ask("move", bad)
	eq([h.mode._dealer.told(0).plays.size(), h.mode._dealer.turn], [1, 1], "none of it counts")
	ok(c.mode._screen.asking(), "and it's still their turn")
	play(seats, cards([4]))
	eq(h.mode._dealer.told(0).plays.size(), 2, "a proper one does")
	done(seats)


func test_someone_leaving_calls_the_hand_off() -> void:
	var seats := match_of()
	var h = seats[0]
	play(seats, cards([0]))
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	eq([h.mode._dealer.number, seats[1].mode.seen.cards], [2, {0: 5, 1: 5}], "a new hand for those who are left")
	ok("doesn't count" in seats[1].hud.notes[-1], "and they're told")
	eq(shows(seats[1], "remove"), [["remove", 2]])
	h.table.players.erase(1)
	h.mode.tick(0.1)
	eq(h.mode._dealer, null, "alone: the game has its winner")
	h.mode.tick(0.1)
	eq(ended(seats), [])
	done(seats)


func test_leaving_while_everyone_aims() -> void:
	var seats := match_of()
	var h = seats[0]
	caught_with(seats, Cards.CHAOS)
	from(seats, 0, {"move": "aim", "at": 2})
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	for s in seats:
		eq(shows(s, "fire"), [], "nobody shoots")
		eq([s.mode.seen.number, s.mode.seen.aiming], [2, []])
		ok(not s.mode._screen._targets.visible, "nothing left to pick")
	eq(h.mode._screen.asking(), h.mode._dealer.turn == 0)
	done(seats)


func test_picking_with_the_keys() -> void:
	var seats := match_of()
	give(seats, 0, [Cards.CHAOS, Cards.ACE, Cards.KING, Cards.QUEEN, Cards.ACE])
	var screen = seats[0].mode._screen
	var fan = seats[0].mode._felt.fan
	screen.fan = fan
	var press := func(key: Key) -> bool: return screen.input(key_press(key))
	press.call(KEY_ENTER)
	press.call(KEY_L)
	eq(seats[0].mode.seen.plays, [], "nothing picked, and nothing to call")
	press.call(KEY_2)
	press.call(KEY_4)
	eq(fan.chosen, [1, 3])
	eq(screen._play.text, "PLAY TWO %s" % Cards.title(seats[0].mode.seen.rank, 2))
	press.call(KEY_1)
	ok(screen._play.disabled, "Chaos goes on its own")
	eq(screen._hint.text, Hand.ON_ITS_OWN.to_upper(), "it says so")
	press.call(KEY_1)
	press.call(KEY_D)
	eq(fan.pointed, 0)
	press.call(KEY_A)
	eq(fan.pointed, 4, "around")
	press.call(KEY_SPACE)
	eq(fan.chosen, [1, 3, 4])
	ok(not press.call(KEY_Q), "other keys are the game's")
	press.call(KEY_ENTER)
	eq(shows(seats[1], "play")[0][1].which, [1, 3, 4])
	ok(not screen.asking() and not press.call(KEY_L), "once")
	seats[1].mode._screen.input(key_press(KEY_L))
	eq(seats[1].mode.seen.called.get("caller"), 1, "L calls it")
	done(seats)


func test_picking_who_to_shoot() -> void:
	var seats := match_of()
	caught_with(seats, Cards.MASTER)
	var screen = seats[0].mode._screen
	var at: int = screen._at
	ok(at in [1, 2], "someone to begin with")
	for i in 3:
		screen.input(key_press(KEY_D))
	eq(screen._at, 2, "no further than the last one")
	screen.input(key_press(KEY_A))
	eq(screen._at, 1)
	eq(screen.buttons_for({"move": "aim", "at": 2}).map(func(b): return b.text), ["P2", "FIRE"])
	ok(not screen.input(key_press(KEY_L)), "nobody to call any more")
	screen.input(key_press(KEY_ENTER))
	eq(shows(seats[1], "fire")[0][1][0].target, 1)
	done(seats)


## However long they are.
func test_there_is_room_for_everyones_name() -> void:
	var seats := match_of()
	var screen = seats[0].mode._screen
	screen.name_of = func(s): return "WWWWWWWWWWWWWWWW%d" % s
	screen._seen.plays = [{"player": 1, "count": 3}] as Array[Dictionary]
	screen._seen.turn = 0
	screen.show_turn(screen._seen)
	await frames(2)
	eq(screen._liar.text, "CALL WWWWWWWWWW.. A LIAR")
	ok(screen._buttons.get_combined_minimum_size().x < 940, "your turn takes %d" % screen._buttons.get_combined_minimum_size().x)
	screen._offer([1, 2, 3])
	ok(screen._targets.get_combined_minimum_size().x < 940, "who to shoot takes %d" % screen._targets.get_combined_minimum_size().x)
	done(seats)


func test_a_new_round_starts_over() -> void:
	var seats := match_of()
	var h = seats[0]
	set_gun(seats, 1, true)
	caught_with(seats, some_card(seats, true))
	for s in seats:
		s.table.round_no = 1
		s.mode.round_won(0)
		for p in s.table.players.values():
			p.health_current = 1
	eq([seats[1].mode.seen.mine, seats[1].mode.seen.turn], [[], -1])
	deal(seats)
	eq([h.mode._dealer.number, h.mode._dealer.in_play()], [1, [0, 1, 2]], "everyone's back")
	eq(h.mode._dealer.guns.clicks, {0: 0, 1: 0, 2: 0}, "with a round in each gun")
	done(seats)


func test_how_long_it_takes() -> void:
	var one := {"cards": [Cards.ACE]}
	var three := {"cards": [Cards.ACE, Cards.ACE, Cards.ACE]}
	ok(Felt.seconds_of_call(three) > Felt.seconds_of_call(one) and Felt.seconds_of_call(three) < 7.0, "%.1f s" % Felt.seconds_of_call(three))
	var shot := func(live: bool, target: int) -> float: return Felt.seconds_of_shots({"shots": [{"shooter": 0, "target": target, "live": live}]})
	ok(shot.call(false, 0) < shot.call(true, 0), "a click's over sooner")
	ok(shot.call(false, 1) < shot.call(false, 0), "and they've got it out already to shoot someone else")
