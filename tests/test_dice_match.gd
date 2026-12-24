extends "res://tests/hand_match.gd"
## Liar's Dice between machines.

const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Cups = preload("res://mod/modes/liars_dice/table/cups.gd")
const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")
const Screen = preload("res://mod/modes/liars_dice/ui/screen.gd")
const Seen = preload("res://mod/modes/liars_dice/rules/item_seen.gd")
const Items = preload("res://mod/modes/liars_dice/items/catalog.gd")
const GameItems = preload("res://mod/sdk/gun/game_items.gd")

## Everything's shown at once.
class QuickCups:
	extends Cups
	var shows := []
	func hand(event: Dictionary, mine: Array, _lies: int) -> void: shows.append([event, mine])
	func use(event: Dictionary, knows: Dictionary, _act, held: Callable) -> void: shows.append([event, knows, held])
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
		s.mode._screen.to_items.connect(s.mode._go_to_items)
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


func test_the_briefcase_and_charges_by_players() -> void:
	var mode := Mode.new()
	eq(mode.needs().charges, 2, "four players, as the menu says")
	var seats := match_of()
	var loads := [-1, -1, 4].map(func(n): return {"number_of_items": n})
	for i in 3:
		loads[i]["sequence_index"] = i
	var custom := {"round_property_array": [{"starting_health": -1, "shell_load_properties": loads,
		"item_properties": range(11).map(func(id): return {"item_id": id, "is_ingame": true})}]}
	var tuned: Dictionary = seats[0].mode.tune(custom, true).round_property_array[0]
	eq(tuned.starting_health, 3, "three players")
	eq(tuned.shell_load_properties.map(func(l): return l.number_of_items), mode.needs().items.slice(0, 2) + [4], "and how many items the host set stays")
	var left: Array = tuned.item_properties.filter(func(ip): return ip.is_ingame and ip.item_id > 0).map(func(ip): return ip.item_id)
	eq(left, [GameItems.CIGARETTES, GameItems.MEDICINE, GameItems.ADRENALINE, GameItems.REMOTE], "nothing that's about the gun")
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
	screen.ask()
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
		ok(not screen._move.visible, "nothing to press until you're asked")
		await frames(3)
		if opener == 1:
			seen.hear({"type": "bid", "player": 1, "count": 1, "face": 2}, 0)
			screen.show_turn(seen)
		screen.ask()
		await frames(3)
		ok(screen._move.visible)
		eq(screen._move.get_combined_minimum_size().x, wide)
		ok(screen._move.size.x >= wide, "room for all of them, %d opened" % opener)
	screen.free()


# --- Items -----------------------------------------------------------------------------------------------------------

func test_your_turn_is_the_games_too() -> void:
	var seats := match_of()
	seats[0].mode._next_hand()
	var turns := func(s) -> Array: return s.table.players.values().map(func(p): return p.has_turn)
	var me = seats[0].table.players[0]
	eq(seats.map(turns), [[true, false, false], [true, false, false]], "it goes by this when someone clicks on an item")
	eq(seats.map(func(s): return s.table.gs.MAIN_active_current_turn_socket), [0, 0])
	eq([me.permissions.items, me.permissions.gun, me.prompts], [true, false, false], "yours are there to click on, the gun isn't")
	ok(not seats[1].table.players[1].permissions.items)
	play(seats, bid(1, 2))
	eq(seats.map(turns), [[false, true, false], [false, true, false]])
	ok(not me.permissions.items and seats[1].table.players[1].permissions.items)
	play(seats, {"move": "liar"})
	eq(turns.call(seats[0]), [false, false, false], "nobody's, while the cups come up")
	done(seats)


func test_only_you_know_what_you_saw() -> void:
	var seats := match_of()
	var h = seats[0].mode
	var c = seats[1].mode
	h._next_hand()
	seats[0].wire.clear()
	var items := use(seats, 0, Items.PEEPHOLE) # the host looks
	eq([h.picking(), c.picking()], [0, 0], "everyone knows they're thinking about it")
	ok(h.picker != null and c.picker == null, "they have to say whose cup")
	ok(not h._screen.asking() and not seats[0].table.players[0].permissions.items, "and nothing else")
	seats[0].ask("pick", {"who": 1})
	eq([h.seen.saw.size(), h.seen.saw[0].player, h.seen.saw[0].value in c.seen.mine], [1, 1, true])
	eq(c.seen.saw, [], "the client isn't told what it was")
	for packet in seats[0].wire:
		eq(packet.payload.get("secret", {}), {}, "not even that there's something")
	eq(c._cups.shows[-1][1], {}, "only that they look")
	eq([h._cups.shows[-1][0].item, h._cups.shows[-1][1]], [Items.PEEPHOLE, {"saw": h.seen.saw[0]}])
	eq([h.picking(), h.picker, items.map(func(i): return i.ended)], [-1, null, [1, 1]], "the game's told they're done, everywhere")
	h.tick(0.1)
	eq([h.seen.turn, c.seen.turn, h._screen.asking()], [0, 0, true], "it's still their turn")
	ok(not seats[0].table.players[0].permissions.gun, "but not for the gun")
	play(seats, bid(1, 2))
	seats[0].wire.clear()
	use(seats, 1, Items.PEEPHOLE) # and now the client does
	seats[1].ask("pick", {"who": 2})
	eq(c.seen.saw, h._dealer.told(1).saw)
	eq(h.seen.saw.size(), 1, "the host's own screen isn't told")
	eq(seats[0].wire.size(), 1, "one packet went to the client, not the one for player 2")
	c.tick(0.1)
	ok(c._screen.asking(), "and may still bid")
	eq(c._screen._saw.get_children().filter(func(r): return not r.is_queued_for_deletion()).size(), 1, "what you saw is there to see")
	done(seats)


func test_new_dice_go_to_who_they_belong_to() -> void:
	var seats := match_of()
	var h = seats[0].mode
	var c = seats[1].mode
	h._next_hand()
	play(seats, bid(1, 2))
	use(seats, 1, Items.RABBITS_FOOT)
	eq([c.picking(), c.picker], [-1, null], "that one's always for your own")
	eq([c.seen.mine, c.seen.mine.size()], [h._dealer.told(1).mine, 5])
	eq(c._cups.shows[-1][1], {"mine": c.seen.mine}, "you get to see them")
	eq(h._cups.shows[-1][1], {}, "the others don't")
	eq(c.seen.standing().count, 1, "the bid stands")
	c.tick(0.1)
	play(seats, bid(2, 2))
	use(seats, 2, Items.PLIERS)
	h.asked(2, "pick", {"who": 1})
	eq([h.seen.dice, c.seen.dice], [{0: 5, 1: 4, 2: 5}, {0: 5, 1: 4, 2: 5}], "everyone can count")
	eq(c.seen.mine, h._dealer.told(1).mine)
	ok(c._screen._news.visible and c._screen._said_of.visible, "you're told which one it was")
	ok(not h._screen._said_of.visible, "nobody else is")
	play(seats, bid(14, 6))
	eq(h.seen.standing().count, 14, "all there are now")
	done(seats)


func test_the_wrong_cup() -> void:
	var seats := match_of()
	var h = seats[0]
	var c = seats[1]
	h.mode._next_hand()
	play(seats, bid(1, 2))
	var items := use(seats, 1, Items.PLIERS)
	for bad in [{"who": 1}, {"who": 9}, {"who": -1}, {"who": "0"}, {}]:
		c.ask("pick", bad)
	h.mode.asked(2, "pick", {"who": 0})
	eq([h.mode.picking(), c.mode.picking(), items[0].ended], [1, 1, 0], "still waiting for theirs")
	ok(c.mode.picker != null, "which they can still give")
	c.ask("move", {"number": 1, "move": bid(3, 3)})
	eq(h.mode.seen.bids.size(), 1, "one thing at a time")
	eq(c.hud.notes[-1], Mode.BUSY)
	c.ask("pick", {"who": 0})
	eq([h.mode.picking(), c.mode.seen.dice, items[1].ended], [-1, {0: 4, 1: 5, 2: 5}, 1])
	c.ask("move", {"number": 1, "move": bid(3, 3)})
	eq(h.mode.seen.bids.size(), 2)
	done(seats)


func test_what_the_game_may_answer() -> void:
	var seats := match_of()
	var h = seats[0].mode
	var may := func(who, id) -> bool:
		return h.begin_request({"packet alias": "interact with item request", "sent_from_socket": who, "item_id": id})
	ok(not may.call(0, Items.PEEPHOLE), "nothing to look at yet")
	h._next_hand()
	ok(may.call(0, Items.PEEPHOLE) and may.call(0, GameItems.CIGARETTES))
	ok(not may.call(1, Items.PEEPHOLE) and not may.call(1, GameItems.CIGARETTES), "not their turn")
	ok(not may.call("0", 1) and not may.call(0, null), "or no request at all")
	for gun in ["pickup shotgun request", "shoot user request"]:
		ok(not h.begin_request({"packet alias": gun, "sent_from_socket": 0}), "nobody has the gun but whoever pays")
	play(seats, bid(15, 6))
	ok(may.call(1, Items.PEEPHOLE) and not may.call(1, Items.PLIERS), "that bid needs every die")
	var invalid := []
	invalid.resize(21)
	invalid.fill(false)
	ok(seats[1].mode.rule_out(1, invalid) and invalid[Items.PLIERS] and invalid.count(true) == 1, "so that one's dark")
	use(seats, 1, Items.PEEPHOLE)
	ok(not may.call(1, GameItems.CIGARETTES), "they have their hands full")
	done(seats)


func test_the_briefcase_waits_for_whoever_still_pays() -> void:
	var seats := match_of()
	var h = seats[0].mode
	h._go_on()
	call_it(seats)
	ok(not h.deals_now(), "someone's next")
	shoots(seats, 2)
	ok(h.deals_now(), "nobody after this one: then a new hand, and something for it")
	done(seats)


func test_the_games_own_items() -> void:
	var seats := match_of()
	var h = seats[0].mode
	h._next_hand()
	play(seats, bid(1, 2))
	h.item_used(seats[0].table.players[1], {"item_id": GameItems.REMOTE, "socket_number": 1})
	play(seats, bid(2, 2))
	eq(seats[1].mode.seen.turn, 0, "the remote turns it around")
	ok(not h.is_out_of(GameItems.REMOTE))
	h.handed_out(GameItems.CIGARETTES)
	ok(h.is_out_of(GameItems.CIGARETTES), "one a round")
	for s in seats:
		s.table.players[1].health_current = 3 # they've had them
	play(seats, bid(15, 6))
	play(seats, {"move": "liar"})
	eq(h._dealer.health[1], 3, "what's lost comes off what they have")
	seats[0].table.players[2].health_current = 0
	ok(h.is_out_of(GameItems.REMOTE), "it's no use to the last two")
	done(seats)


func test_your_items_with_a_controller() -> void:
	var seats := match_of()
	var h = seats[0].mode
	h._next_hand()
	var me = seats[0].table.players[0]
	me.bp_turn = Control.new()
	tree().root.add_child(me.bp_turn)
	for button in ["shotgun", "inventory grid 0", "inventory grid 1"]:
		var b := Button.new()
		b.name = "c button " + button
		me.bp_turn.add_child(b)
	me.user_inventory_instance_array = [null, me]
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	ok(h._screen.input(pad) and me.prompts, "the game's own buttons for them")
	eq(me.bp_turn.get_children().map(func(b): return [b.visible, b.has_focus()]), [[false, false], [true, false], [true, true]], "from the first there is, and not the gun's")
	pad.button_index = JOY_BUTTON_A
	ok(not h._screen.input(pad), "which hear everything now")
	eq(h.seen.bids, [])
	me.bp_turn.free()
	done(seats)


func test_someone_leaves_after_an_item() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	use(seats, 0, Items.PEEPHOLE)
	h.ask("pick", {"who": 2})
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	eq([h.mode._dealer.number, seats[1].mode.seen.dice, h.mode.seen.saw], [2, {0: 5, 1: 5}, []])
	done(seats)


func test_someone_leaves_while_you_pick() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	play(seats, bid(1, 2))
	var items := use(seats, 1, Items.PEEPHOLE)
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	eq([h.mode.picking(), seats[1].mode.picking(), seats[1].mode.picker], [-1, -1, null], "never mind")
	eq(items.map(func(i): return i.ended), [1, 1], "and the game goes on")
	eq(h.mode._dealer.number, 2)
	done(seats)


func test_someone_leaves_while_you_steal() -> void:
	var seats := match_of()
	var h = seats[0]
	h.mode._next_hand()
	play(seats, bid(1, 2))
	for s in seats: # what the game does once they've had their adrenaline
		s.table.players[1].is_interacting_with_item = true
		s.table.players[1].is_stealing_item = true
	seats[1].mode.tick(0.1)
	ok(seats[1].table.players[1].is_stealing_item, "it's their turn")
	for s in seats:
		s.table.players.erase(2)
	h.mode.tick(0.1)
	seats[1].mode.tick(0.1)
	eq([h.mode._dealer.number, h.mode._dealer.turn], [2, 0], "somebody else's now")
	for s in seats:
		s.mode.tick(0.1)
		var p = s.table.players[1]
		eq([p.is_stealing_item, p.is_interacting_with_item], [false, false])
	play(seats, bid(1, 2))
	seats[1].mode.tick(0.1)
	ok(seats[1].mode._screen.asking(), "and later they can go on")
	done(seats)


func test_your_bot_goes_by_what_it_has() -> void:
	var seats := match_of()
	var h = seats[0].mode
	h._next_hand()
	h.session.args["new-items"] = "1" # testing: as soon as it can
	var rng := RandomNumberGenerator.new()
	eq(h.bot_item(0, rng), {}, "nothing there")
	seats[0].table.gs.MAIN_inventory_by_socket[0] = [{}, {"item_id": GameItems.REMOTE}, {"item_id": Items.PLIERS}]
	eq(h.bot_item(0, rng).item, Items.PLIERS)
	done(seats)
