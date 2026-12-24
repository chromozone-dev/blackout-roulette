extends "res://tests/hand_match.gd"
## Liar's Dice between machines.

const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Cups = preload("res://mod/modes/liars_dice/table/cups.gd")
const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")
const Screen = preload("res://mod/modes/liars_dice/ui/screen.gd")
const Seen = preload("res://mod/modes/liars_dice/rules/item_seen.gd")
const Items = preload("res://mod/modes/liars_dice/items/catalog.gd")
const ItemRound = preload("res://mod/modes/liars_dice/rules/item_round.gd")

## Everything's shown at once.
class QuickCups:
	extends Cups
	var shows := []
	func hand(event: Dictionary, mine: Array, _lies: int, items := {}, given := {}) -> void: shows.append([event, mine, items, given])
	func use(event: Dictionary, knows: Dictionary) -> void: shows.append([event, knows])
	func call_out(event: Dictionary) -> void: shows.append(event)
	func turn_to(_socket: int) -> void: pass
	func remove(_socket: int) -> void: pass
	func peek(socket: int, on: bool) -> void: shows.append([socket, on])
	func then(what: Callable) -> void: what.call()


class QuickScreen:
	extends "res://mod/modes/liars_dice/ui/screen.gd"
	func show_call(_call: Dictionary) -> void: _asking = false


func match_of(charges := 2) -> Array:
	var seats := seats_in("liars_dice", charges)
	for s in seats:
		swap(s, "_cups", QuickCups.new())
		swap(s, "_screen", QuickScreen.new())
		s.mode._screen.chosen.connect(s.mode._choose)
		s.mode.seen.me = s.table.local_socket()
		s.wire.clear()
	return seats


func bid(count: int, face: int) -> Dictionary:
	return {"move": "bid", "count": count, "face": face}


func test_you_only_ever_get_your_own_dice() -> void:
	var seats := match_of()
	var host = seats[0].mode
	host._next_hand()
	for i in 2:
		eq(seats[i].mode.seen.mine, host._dealer.told(i).mine, "player %d has their dice" % i)
	eq(seats[1].mode.seen.mine.size(), 5)
	eq(seats[0].wire.size(), 1, "the client got one packet: not the one for player 2")
	play(seats, bid(1, 2))
	play(seats, bid(1, 3))
	for packet in seats[0].wire:
		var payload: Dictionary = packet.payload
		eq(payload.get("mine", seats[1].mode.seen.mine), seats[1].mode.seen.mine, "nobody else's in a packet")
		ok(not "cups" in str(payload), "and none shown yet")
	done(seats)


func test_a_hand_from_the_first_bid_to_the_shot() -> void:
	var seats := match_of()
	var host = seats[0].mode
	host._next_hand()
	eq([seats[0].mode.seen.turn, seats[1].mode.seen.turn], [0, 0], "the first one opens, everyone knows")
	ok(seats[0].table.players[0].cursor.on, "and has the pointer")
	ok(not seats[1].table.players[1].cursor.on, "the others don't")
	play(seats, bid(1, 2))
	play(seats, bid(2, 2))
	eq(seats[1].mode.seen.standing(), {"player": 1, "count": 2, "face": 2}, "the client's own bid came back")
	eq(seats[0].mode.seen.standing(), seats[1].mode.seen.standing(), "the same on both")
	play(seats, bid(15, 6))
	eq(seats[0].mode.seen.turn, 0)
	play(seats, {"move": "liar"})
	var call: Dictionary = seats[1].mode._cups.shows[-1]
	eq(call.type, "call", "the client sees the cups come up")
	eq(call.cups[0], host._dealer.told(0).mine, "with what was really in them")
	var loser: int = 0 if call.found == 15 else 2
	eq(call.losers, [loser])
	eq([seats[0].table.game.centerpiece.faces, seats[1].table.game.centerpiece.faces], [loser, loser], "the gun turns to them")
	eq(seats[0].table.game.said.map(func(p): return [p["packet alias"], p.sent_from_socket]), [["pickup shotgun", loser], ["shoot user", loser]], "and the host has them use it")
	eq(seats[0].table.game.said[1].shooter_socket_target, loser, "on themselves")
	eq(seats[1].table.game.said, [], "the host does, nobody else")
	done(seats)


## What the game does after "shoot user": the shot, the charge, and then it wants the gun loaded.
func shoots(seats: Array, who: int) -> void:
	for s in seats:
		s.mode.shot_fired(who, who, "live", 1, {})
		if s.table.players.has(who):
			s.table.players[who].health_current -= 1
	for i in [1, 0]: # the host's answer has to reach a client who's ready for it
		seats[i].mode.deal()


## The one who's up bids exactly what's there, and the next one says so.
func call_it(seats: Array) -> Dictionary:
	var hand = seats[0].mode._dealer._hand
	var faces := range(2, 7).filter(func(f): return hand.count(f) > 0)
	play(seats, bid(hand.count(faces[0]), faces[0]))
	play(seats, {"move": "spot_on"})
	return seats[1].mode._cups.shows[-1]


func payers(seats: Array) -> Array:
	return seats[0].table.game.said.filter(func(p): return p["packet alias"] == "shoot user").map(func(p): return p.sent_from_socket)


func test_spot_on_and_everyone_else_pays() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._go_on()
	var call := call_it(seats)
	eq([call.call, call.right, call.caller, call.losers], ["spot_on", true, 1, [2, 0]], "around the table, whoever bid it last")
	eq(payers(seats), [2], "one after the other")
	var docked: int = seats[1].table.game.centerpiece.docked
	shoots(seats, 2)
	eq(payers(seats), [2, 0], "it's straight on to the next one")
	eq(seats.map(func(s): return s.table.game.centerpiece.faces), [0, 0], "the gun too, on both")
	eq(seats[1].table.game.centerpiece.docked, docked, "without going back first")
	eq(h.table.gs.MAIN_active_sequence_dict.sequence_in_shotgun, ["live"], "with another round in it")
	shoots(seats, 0)
	eq([h.mode._dealer.number, seats[1].mode.seen.number], [2, 2], "and then a new hand")
	eq(seats[1].mode.seen.turn, 0, "opened by one who paid: whoever bid it")
	eq(payers(seats).size(), 2)
	done(seats)


func test_not_spot_on() -> void:
	var seats := match_of()
	seats[0].mode._go_on()
	play(seats, bid(15, 6))
	play(seats, {"move": "spot_on"})
	eq(payers(seats), [1], "whoever called it pays")
	shoots(seats, 1)
	eq(seats[1].mode.seen.turn, 1, "and opens")
	done(seats)


func test_leaving_while_others_pay() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._go_on()
	call_it(seats)
	for s in seats:
		s.table.players.erase(2) # with the gun in their hands
	h.mode.tick(0.1)
	eq(payers(seats), [2, 0], "the next one's up")
	shoots(seats, 0)
	eq(h.mode._dealer.number, 2, "and it goes on")
	h.mode.tick(0.1)
	eq(h.mode._dealer.number, 2, "once")
	done(seats)

	seats = match_of(1) # everyone else is on their last charge: whoever called it has won
	h = seats[0]
	h.mode._go_on()
	call_it(seats)
	ok(h.mode._dealer.is_over())
	for s in seats:
		s.table.players.erase(1) # but they don't wait for it
	h.mode.tick(0.1)
	h.mode.tick(0.1)
	shoots([h, h], 2)
	eq(payers(seats), [2, 0], "the game goes by who's alive: they still pay")
	h.mode.round_won(0)
	eq([h.mode._payer, h.mode._payers], [-1, []])
	h.mode._game_says(0, "shoot user", 13, {})
	eq(payers(seats).size(), 2, "nobody shoots after it's over")
	done(seats)


func test_picking_a_bid() -> void:
	var seats := match_of()
	seats[0].mode._next_hand()
	play(seats, bid(4, 5)) # by the host; the client's next
	var screen = seats[1].mode._screen
	var picked := []
	screen.chosen.connect(func(move): picked.append(move))
	ok(screen.asking())
	eq([screen._count, screen._face], [5, 5], "one more of the same to begin with")
	var press := func(key: Key) -> bool: return screen.input(key_press(key))
	press.call(KEY_A)
	eq([screen._count, screen._face], [5, 4], "another number takes one more")
	press.call(KEY_D)
	press.call(KEY_D)
	eq([screen._count, screen._face], [5, 6], "but it doesn't take any away again")
	press.call(KEY_S)
	press.call(KEY_S)
	eq(screen._count, 4, "down to what beats the bid")
	press.call(KEY_D)
	eq([screen._count, screen._face], [2, 1], "half as many ones")
	for i in 20:
		press.call(KEY_W)
	eq(screen._count, 15, "no more than there are")
	ok(not press.call(KEY_Q), "other keys are the game's")
	press.call(KEY_ENTER)
	eq(picked, [bid(15, 1)])
	eq(seats[1].mode.seen.standing().count, 15, "and that's what was bid")
	ok(not screen.asking() and not press.call(KEY_L), "once")
	done(seats)


func test_calling_with_the_keys() -> void:
	for t in [[KEY_L, "liar"], [KEY_O, "spot_on"]]:
		var seats := match_of()
		seats[0].mode._go_on()
		var press := func(i: int) -> bool: return seats[i].mode._screen.input(key_press(t[0]))
		press.call(0)
		eq(seats[0].mode.seen.bids, [], "nothing to call yet")
		ok(seats[0].mode._screen._spot_on.disabled and seats[0].mode._screen._liar.disabled)
		play(seats, bid(4, 5))
		press.call(1)
		eq(seats[1].mode.seen.called.get("call"), t[1])
		done(seats)


func test_what_the_screen_says_about_a_call() -> void:
	var screen = Screen.new()
	tree().root.add_child(screen)
	screen.name_of = func(s): return ["Ann", "Bob", "Cat"][s]
	screen._seen.me = 0
	var call := {"caller": 1, "call": "spot_on", "bidder": 0, "count": 3, "face": 2, "found": 3, "right": true, "losers": [2, 0]}
	var said := func(changes: Dictionary) -> Array:
		var c := call.duplicate()
		c.merge(changes, true)
		screen.show_call(c)
		var before: String = screen._verdict.text
		screen.show_verdict(c)
		return [before, screen._verdict.text]
	eq(said.call({}), ["BOB CALLS IT SPOT ON.", "SPOT ON. EVERYONE BUT BOB PAYS."])
	eq(said.call({"caller": 0, "bidder": 2, "losers": [1, 2]}), ["YOU CALL IT SPOT ON.", "SPOT ON. EVERYONE BUT YOU PAYS."])
	eq(said.call({"losers": [0]}), ["BOB CALLS IT SPOT ON.", "SPOT ON. YOU PAY."], "two players")
	eq(said.call({"found": 5, "right": false, "losers": [1]})[1], "NOT SPOT ON. BOB PAYS.")
	eq(said.call({"call": "liar", "found": 2, "losers": [0]}), ["BOB CALLS YOU A LIAR.", "IT WAS A LIE. YOU PAY."])
	screen.free()


func test_the_host_believes_nobody() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	h.mode._next_hand()
	c.ask("move", {"number": 1, "move": bid(3, 3)})
	eq(h.mode._dealer.told(0).bids, [], "not their turn")
	eq(c.wire[-1].payload.move, bid(3, 3), "it did get there")
	ok("refused" in h.wire.map(func(p): return p.about), "and they hear it won't do")
	play(seats, bid(3, 3))
	for bad in [{}, {"move": 5}, {"move": "bid"}, bid(2, 2), bid(99, 6), bid(-1, 9), {"move": "bid", "count": "4", "face": []}, {"move": "spot"}]:
		c.ask("move", {"number": 1, "move": bad})
	for bad in [{}, {"number": 1}, {"number": "1", "move": bid(4, 4)}, {"number": 1, "move": "liar"}, {"number": 0, "move": bid(4, 4)}]:
		c.ask("move", bad)
	eq(h.mode._dealer.told(0).bids.size(), 1, "none of it counts")
	h.receive({"packet alias": "ask", "mode": "liars_dice", "about": "move", "payload": {"number": 1, "move": bid(4, 4)}, "socket": 1}, 77)
	eq(h.mode._dealer.told(0).bids.size(), 1, "nor does a stranger's")
	c.receive({"packet alias": "gamemode", "mode": "buckshot", "about": "events", "payload": {"events": [], "turn": 2}}, 1)
	eq(c.mode.seen.turn, 1, "a packet for another gamemode is left alone")
	c.ask("move", {"number": 1, "move": bid(4, 4)})
	eq(h.mode._dealer.told(0).bids.size(), 2, "but a proper one still does")
	done(seats)


func test_a_refused_move_can_be_made_again() -> void:
	var seats := match_of()
	seats[0].mode._next_hand()
	play(seats, bid(1, 4))
	var c = seats[1]
	var screen = c.mode._screen
	var cursor = c.table.players[1].cursor
	screen._choose(bid(1, 2)) # too low: the buttons don't offer it
	ok(screen.asking(), "still their turn")
	ok(cursor.on, "with the pointer back for the buttons")
	screen._choose(bid(2, 4))
	eq(c.mode.seen.standing().count, 2)
	ok(not screen.asking() and not cursor.on, "and that one's taken")
	done(seats)


func test_everyone_sees_you_peek_but_not_what_at() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	h.mode._next_hand()
	for s in seats:
		s.wire.clear()
		s.mode._cups.shows.clear()
	c.mode._bot_peeks = true
	c.mode.tick(0.1)
	c.mode.tick(0.1)
	eq(c.mode._cups.shows, [[1, true]], "your cup goes up once")
	eq(h.mode._cups.shows, [[1, true]], "and the others see that")
	ok(c.heads.nod < 0.0, "your head goes down")
	eq(h.wire.map(func(p): return [p.about, p.payload]), [["peek", {"socket": 1, "on": true}]], "that's all they're told")
	c.mode._bot_peeks = false
	c.mode.tick(0.1)
	eq(h.mode._cups.shows, [[1, true], [1, false]])
	eq(c.heads.nod, 0.0)
	h.mode._bot_peeks = true
	h.mode.tick(0.1)
	eq(c.mode._cups.shows[-1], [0, true], "the host too")
	eq(c.mode.seen.mine.size(), 5)
	done(seats)


func test_no_peeking_when_there_is_nothing_to_see() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	for bad in [{}, {"number": 1}, {"number": 1, "on": 1}, {"number": 7, "on": true}]:
		h.mode.asked(1, "peek", bad)
	h.mode.asked(9, "peek", {"number": 1, "on": true})
	eq(h.mode._cups.shows.size(), 1, "only the hand so far")
	play(seats, bid(1, 2))
	play(seats, {"move": "liar"})
	h.mode._cups.shows.clear()
	h.mode.asked(1, "peek", {"number": 1, "on": true})
	h.mode._bot_peeks = true
	h.mode.tick(0.1)
	eq(h.mode._cups.shows, [], "the cups are up already")
	h.table.players[0].health_current = 0
	h.mode._next_hand()
	h.mode._cups.shows.clear()
	h.mode.tick(0.1)
	eq(h.mode._cups.shows, [], "you have none when you're out")
	done(seats)


func test_someone_leaving_calls_the_hand_off() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	play(seats, bid(1, 2))
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	eq(h.mode._dealer.number, 2, "a new hand")
	eq(seats[1].mode.seen.dice, {0: 5, 1: 5}, "of those who are left")
	eq(seats[1].mode.seen.bids, [])
	ok("doesn't count" in seats[1].hud.notes[-1], "and they're told")
	h.table.players.erase(1)
	h.mode.tick(0.1)
	eq(h.mode._dealer, null, "alone: the game has its winner")
	h.mode.tick(0.1)
	done(seats)


func test_health_is_what_the_game_says() -> void:
	var seats := match_of()
	var h = seats[0]
	h.table.players[2].health_current = 0
	h.mode._next_hand()
	eq(h.mode._dealer.in_play(), [0, 1], "whoever's out doesn't play")
	eq(seats[1].mode.seen.dice, {0: 5, 1: 5})
	h.table.round_no = 1
	for p in h.table.players.values():
		p.health_current = 2
	h.mode._next_hand()
	eq([h.mode._dealer.number, h.mode._dealer.in_play().size()], [1, 3], "a new round starts over")
	done(seats)


func test_no_briefcase_and_charges_by_players() -> void:
	var mode := Mode.new()
	eq(mode.needs().charges, 2, "four players, as the menu says")
	var seats := match_of()
	var custom := {"round_property_array": [{"starting_health": -1, "item_properties": [], "shell_load_properties": [{"sequence_index": 0, "number_of_items": -1}, {"sequence_index": 1, "number_of_items": 4}]}]}
	var tuned: Dictionary = seats[0].mode.tune(custom, true)
	eq(tuned.round_property_array[0].starting_health, 3, "three players")
	eq(tuned.round_property_array[0].shell_load_properties.map(func(l): return l.number_of_items), [0, 0], "whatever the host set")
	eq(custom.round_property_array[0].shell_load_properties[1].number_of_items, 4, "the host's own settings stay")
	custom.round_property_array[0].starting_health = 5
	eq(seats[0].mode.tune(custom, true).round_property_array[0].starting_health, 5, "charges the host picked stay")
	done(seats)


func test_how_long_a_call_takes() -> void:
	var call := {"cups": {0: [1, 2, 3, 4, 5], 1: [2, 2, 2, 2, 2], 3: [6, 6, 6, 6, 6]}, "caller": 1, "bidder": 0, "found": 6}
	eq(Cups.order(call), [1, 3, 0], "around from the caller, the bidder last")
	ok(Cups.seconds_of(call) > 6.0 and Cups.seconds_of(call) < 10.0, "%.1f s" % Cups.seconds_of(call))
	call.found = 0
	ok(Cups.seconds_of(call) > 5.0)


## A host's own move goes through at once: the buttons are gone and back in the same frame. Godot 4.1 has lost a size over that.
func test_the_controls_after_a_call() -> void:
	var screen = Screen.new()
	tree().root.add_child(screen)
	var seen := Seen.new(0)
	seen.hear({"type": "hand", "number": 1, "starter": 0, "dice": {0: 5, 1: 5}}, 0, [1, 2, 3, 4, 5])
	screen.shaking(seen)
	screen.show_turn(seen)
	await frames(3)
	var wide: float = screen._move.get_combined_minimum_size().x
	ok(wide > 300 and wide < 960, "%d wide" % wide)
	screen._choose({"move": "liar"})
	ok(not screen._move.visible)
	screen.show_call({"caller": 0, "call": "liar", "bidder": 1, "count": 3, "face": 2, "found": 1, "right": true, "losers": [1]})
	await frames(3)
	screen.hide_all()
	for opener in [0, 1]:
		seen.hear({"type": "hand", "number": 2 + opener, "starter": opener, "dice": {0: 5, 1: 5}}, opener, [1, 2, 3, 4, 5])
		screen.shaking(seen)
		screen.show_turn(seen)
		await frames(3)
		if opener == 1:
			ok(not screen._move.visible, "nothing to press while someone else is up")
			seen.hear({"type": "bid", "player": 1, "count": 1, "face": 2}, 0)
			screen.show_turn(seen)
			await frames(3)
		ok(screen._move.visible)
		eq(screen._move.get_combined_minimum_size().x, wide)
		ok(screen._move.size.x >= wide, "room for all of them, %d opened" % opener)
	screen.free()


# --- Items -----------------------------------------------------------------------------------------------------------

func use(item: String, target := -1) -> Dictionary:
	return {"move": "item", "item": item, "target": target}


## A hand where everyone has all three.
func with_items(charges := 2) -> Array:
	var seats := match_of(charges)
	seats[0].mode._ready_dealer()
	for s in 3:
		seats[0].mode._dealer.items[s] = Items.keys()
	seats[0].mode._next_hand()
	return seats


func test_everyone_sees_what_everyone_has() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	var shown: Array = seats[1].mode._cups.shows[0]
	eq([shown[2], shown[3]], [h.mode._dealer.items, h.mode._dealer.items], "one each to begin with, all of them new")
	for s in seats:
		eq(s.mode.seen.items, h.mode._dealer.items)
		eq(s.mode.seen.my_items().size(), 1)
	play(seats, bid(15, 2))
	play(seats, {"move": "liar"})
	shoots(seats, 0)
	shown = seats[1].mode._cups.shows[-1]
	eq([shown[3].keys(), shown[3][0].size(), shown[2][0].size()], [[0], 1, 2], "whoever paid gets another")
	done(seats)


func test_only_you_know_what_you_saw() -> void:
	var seats := with_items()
	var h = seats[0].mode
	var c = seats[1].mode
	seats[0].wire.clear()
	play(seats, use(Items.PEEPHOLE, 1)) # the host looks
	eq([h.seen.saw.size(), h.seen.saw[0].player, h.seen.saw[0].value in c.seen.mine], [1, 1, true])
	eq(c.seen.saw, [], "the client isn't told what it was")
	for packet in seats[0].wire:
		eq(packet.payload.get("secret", {}), {}, "not even that there's something")
	eq(c._cups.shows[-1][1], {}, "only that they look")
	eq([h._cups.shows[-1][0].item, h._cups.shows[-1][1]], [Items.PEEPHOLE, {"saw": h.seen.saw[0]}])
	eq([h.seen.turn, c.seen.turn], [0, 0], "it's still their turn")
	play(seats, bid(1, 2))
	seats[0].wire.clear()
	play(seats, use(Items.PEEPHOLE, 2)) # and now the client does
	eq(c.seen.saw, h._dealer.told(1).saw)
	eq(h.seen.saw.size(), 1, "the host's own screen isn't told")
	eq(seats[0].wire.size(), 1, "one packet went to the client, not the one for player 2")
	ok(c._screen.asking(), "and may still bid")
	ok(c.seen.used and c._screen._things.is_empty(), "but one item a turn")
	done(seats)


func test_new_dice_go_to_who_they_belong_to() -> void:
	var seats := with_items()
	var h = seats[0].mode
	var c = seats[1].mode
	play(seats, bid(1, 2))
	play(seats, use(Items.RABBITS_FOOT))
	eq([c.seen.mine, c.seen.mine.size()], [h._dealer.told(1).mine, 5])
	eq(c._cups.shows[-1][1], {"mine": c.seen.mine}, "you get to see them")
	eq(h._cups.shows[-1][1], {}, "the others don't")
	eq(c.seen.standing().count, 1, "the bid stands")
	play(seats, bid(2, 2))
	h.asked(2, "move", {"number": 1, "move": use(Items.PLIERS, 1)})
	eq([h.seen.dice, c.seen.dice], [{0: 5, 1: 4, 2: 5}, {0: 5, 1: 4, 2: 5}], "everyone can count")
	eq(c.seen.mine, h._dealer.told(1).mine)
	ok(c._screen._news.visible and c._screen._said_of.visible, "you're told which one it was")
	ok(not h._screen._said_of.visible, "nobody else is")
	play(seats, bid(14, 6))
	eq(h.seen.standing().count, 14, "all there are now")
	done(seats)


func test_items_the_host_refuses() -> void:
	var seats := with_items()
	var h = seats[0]
	var c = seats[1]
	c.ask("move", {"number": 1, "move": use(Items.RABBITS_FOOT)})
	eq(h.mode._dealer.items[1].size(), 3, "not their turn")
	play(seats, bid(1, 2))
	for bad in [{"move": "item"}, use("gun", 0), use(Items.PEEPHOLE), use(Items.PEEPHOLE, 1), use(Items.PEEPHOLE, 9), {"move": "item", "item": 3, "target": "x"}, {"move": "item", "item": Items.PLIERS, "target": null}]:
		c.ask("move", {"number": 1, "move": bad})
	eq(h.mode._dealer.items[1].size(), 3)
	ok(c.mode._screen.asking(), "and they can go on")
	c.ask("move", {"number": 1, "move": use(Items.PEEPHOLE, 0)})
	c.ask("move", {"number": 1, "move": use(Items.PLIERS, 0)})
	eq(h.mode._dealer.items[1], [Items.RABBITS_FOOT, Items.PLIERS], "one a turn")
	done(seats)


func test_new_round_new_items() -> void:
	var seats := with_items(1)
	var h = seats[0]
	play(seats, bid(15, 6))
	play(seats, {"move": "liar"})
	shoots(seats, 0)
	eq(seats[1].mode.seen.items[0], [], "nothing in front of someone who's out")
	h.table.round_no = 1
	for s in seats:
		for p in s.table.players.values():
			p.health_current = 1
	h.mode._next_hand()
	eq(h.mode._dealer.items.values().map(func(it): return it.size()), [1, 1, 1], "all over again")
	eq(seats[1].mode.seen.items, h.mode._dealer.items)
	done(seats)


func test_picking_an_item() -> void:
	var seats := with_items()
	play(seats, bid(4, 5))
	var c = seats[1]
	var screen = c.mode._screen
	var picked := []
	screen.chosen.connect(func(move): picked.append(move))
	var press := func(key: Key) -> bool: return screen.input(key_press(key))
	eq(screen._things.size(), 3)
	press.call(KEY_1)
	ok(screen._uses.visible and not screen._move.visible, "what to do with it, instead of your bid")
	ok("ONE DIE" in screen._hint.text, "and what it does")
	eq(screen._target, 0, "someone's picked already")
	press.call(KEY_D)
	eq(screen._target, 2)
	press.call(KEY_L)
	eq(picked, [], "you're not calling anyone now")
	press.call(KEY_1)
	ok(screen._move.visible and not screen._uses.visible, "it goes back")
	press.call(KEY_2)
	eq([screen._item, screen._target], [Items.RABBITS_FOOT, -1], "that one's for yourself")
	press.call(KEY_1)
	press.call(KEY_ENTER)
	eq(picked, [use(Items.PEEPHOLE, 0)])
	ok(screen.asking() and screen._move.visible, "and then it's still your turn")
	ok(not press.call(KEY_1), "but one item a turn")
	eq(screen._saw.get_children().filter(func(r): return not r.is_queued_for_deletion()).size(), 1, "what you saw is there to see")
	press.call(KEY_ENTER)
	eq([picked.size(), c.mode.seen.bids.size()], [2, 2])
	done(seats)


func test_the_pliers_when_nobody_can_miss_a_die() -> void:
	var seats := with_items()
	play(seats, bid(15, 5))
	var screen = seats[1].mode._screen
	screen.input(key_press(KEY_3))
	eq(screen._item, "", "there's no third key: nobody ever has three")
	screen._pick_thing(Items.PLIERS)
	ok(screen._use.disabled and screen._hint.text == Items.NEEDS_THEM_ALL.to_upper(), "and it says why")
	screen.input(key_press(KEY_ENTER))
	ok(screen.asking())
	done(seats)


func test_someone_leaves_after_an_item() -> void:
	var seats := with_items()
	var h = seats[0]
	play(seats, use(Items.PEEPHOLE, 2))
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	eq([h.mode._dealer.number, seats[1].mode.seen.dice, h.mode.seen.saw], [2, {0: 5, 1: 5}, []])
	ok(not 2 in seats[1].mode._cups.shows[-1][3], "nothing for them")
	done(seats)
