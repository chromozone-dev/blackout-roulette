extends "res://tests/test_case.gd"

const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")
const Bot = preload("res://mod/modes/liars_dice/rules/bot.gd")
const Hand = preload("res://mod/modes/liars_dice/rules/hand.gd")
const Odds = preload("res://mod/modes/liars_dice/rules/odds.gd")
const Round = preload("res://mod/modes/liars_dice/rules/round.gd")
const Stakes = preload("res://mod/modes/liars_dice/rules/stakes.gd")

const LIAR := {"move": "liar"}
const SPOT_ON := {"move": "spot_on"}


func dice_of(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng


func bid(count, face) -> Dictionary:
	return {"move": "bid", "count": count, "face": face}


func said(count: int, face: int) -> Dictionary:
	return {"count": count, "face": face}


## A round with a hand on the table: these are the cups, seat 0 first.
func dealt(cups: Array, settings := {}, charges := 3) -> Round:
	var r := Round.new(range(cups.size()), charges, settings, dice_of(1))
	for s in cups.size():
		r.dice[s] = cups[s].size()
	r.shake()
	r._hand._cups = {}
	for s in cups.size():
		r._hand._cups[s] = cups[s].duplicate()
	return r


func types(answer: Dictionary) -> Array:
	return answer.events.map(func(e): return e.type)


func event(answer: Dictionary, type: String) -> Dictionary:
	for e in answer.events:
		if e.type == type:
			return e
	return {}


# --- Bids --------------------------------------------------------------------------------------------------

func test_what_beats_what() -> void:
	for t in [ # [the bid, what it's up against, why not]
		[said(4, 5), {}, ""], [said(1, 2), {}, ""], [said(20, 6), {}, ""],
		[said(1, 1), {}, Bids.NO_ONES_YET],
		[said(4, 6), said(4, 5), ""], [said(5, 2), said(4, 5), ""], [said(9, 2), said(4, 5), ""],
		[said(4, 5), said(4, 5), Bids.TOO_LOW], [said(4, 4), said(4, 5), Bids.TOO_LOW], [said(3, 6), said(4, 5), Bids.TOO_LOW],
		[said(4, 1), said(7, 5), ""], [said(3, 1), said(7, 5), Bids.TOO_FEW_ONES], [said(3, 1), said(6, 6), ""], [said(1, 1), said(1, 2), ""],
		[said(9, 2), said(4, 1), ""], [said(8, 6), said(4, 1), Bids.NOT_DOUBLE],
		[said(5, 1), said(4, 1), ""], [said(4, 1), said(4, 1), Bids.TOO_LOW],
		[said(21, 6), said(20, 5), Bids.TOO_MANY], [said(21, 2), {}, Bids.TOO_MANY],
	]:
		eq(Bids.refusal(t[0].count, t[0].face, t[1], 20), t[2], "%s after %s" % [t[0], t[1]])


func test_what_isnt_a_bid() -> void:
	for t in [[0, 5], [-3, 5], [4, 0], [4, 7], [4, -1], [null, 5], [4, null], ["4", 5], [4.0, 5], [4, 5.5], [[4], {}], [true, 2]]:
		eq(Bids.refusal(t[0], t[1], {}, 20), Bids.NOT_A_BID, str(t))


func test_the_open_bids_are_the_ones_that_arent_refused() -> void:
	for on_table in [2, 5, 9]:
		var row := Bids.open({}, on_table)
		eq(row.size(), on_table * 5, "opening: any face, no ones")
		for standing in row + [said(1, 1), said(on_table, 1)] + [{}]:
			var allowed := []
			for face in Bids.FACES:
				var counts := range(1, on_table + 3).filter(func(n): return Bids.refusal(n, face, standing, on_table) == "")
				eq(Bids.least(face, standing, on_table), counts[0] if counts else 0, "fewest %ds after %s" % [face, standing])
				allowed.append_array(counts.map(func(n): return said(n, face)))
			var open := Bids.open(standing, on_table)
			eq(open.size(), allowed.size(), "after %s" % standing)
			ok(open.all(func(b): return b in allowed), "after %s" % standing)


func test_bids_only_go_up() -> void:
	# Every bid beats exactly the ones before it: no way around in circles.
	var row := Bids.open(said(1, 2), 8)
	for i in row.size():
		for j in row.size():
			eq(Bids.refusal(row[i].count, row[i].face, row[j], 8) == "", i > j, "%s after %s" % [row[i], row[j]])


func test_the_highest_bid() -> void:
	eq(Bids.open(said(20, 6), 20)[0], said(10, 1), "after twenty sixes there are still ones")
	eq(Bids.open(said(20, 1), 20), [] as Array[Dictionary], "after twenty ones there's nothing")
	eq(Bids.least(6, said(10, 1), 20), 0, "twenty-one sixes isn't on")
	eq(Bids.least(6, said(9, 1), 20), 19)
	# So whoever's next has to call.
	var r := dealt([[1, 1], [1, 1]])
	r.play(0, bid(4, 6))
	r.play(1, bid(4, 1))
	for move in [bid(4, 1), bid(5, 1), bid(4, 6), bid(9, 2)]:
		ok(r.play(0, move).why != "", str(move))
	var call := r.play(0, LIAR)
	eq([event(call, "call").found, event(call, "call").losers], [4, [0]], "and they were all there")


func test_ones_are_wild() -> void:
	eq(Bids.matching([1, 1, 5, 5, 3], 5), 4)
	eq(Bids.matching([1, 1, 5, 5, 3], 2), 2)
	eq(Bids.matching([1, 1, 5, 5, 3], 1), 2, "but only ones are ones")


# --- A hand --------------------------------------------------------------------------------------------------

func test_shaking() -> void:
	var seen := [0, 0, 0, 0, 0, 0]
	var rng := dice_of(3)
	for i in 300:
		var h := Hand.new({0: 5, 2: 3}, rng)
		eq([h.own(0).size(), h.own(1).size(), h.own(2).size(), h.on_table], [5, 0, 3, 8])
		for d in h.own(0) + h.own(2):
			seen[d - 1] += 1
	ok(seen.min() > 340 and seen.max() < 460, "even: %s" % [seen])
	eq(Hand.new({0: 5, 1: 5}, dice_of(9)).own(1), Hand.new({0: 5, 1: 5}, dice_of(9)).own(1), "the same dice from the same generator")


func test_a_hand_goes_around() -> void:
	var r := dealt([[5, 5, 2], [1, 3, 4], [5, 6, 6]])
	eq(r.turn, 0)
	var first := r.play(0, bid(2, 5))
	eq(first, {"why": "", "events": [{"type": "bid", "player": 0, "count": 2, "face": 5, "over": {}}]})
	eq(r.turn, 1)
	eq(r.play(1, bid(3, 5)).events[0].over, said(2, 5))
	r.play(2, bid(4, 5))
	eq(r.turn, 0, "and around again")
	var end := r.play(0, LIAR)
	eq(types(end), ["call", "loss"])
	eq(end.events[0], {
		"type": "call", "caller": 0, "call": "liar", "bidder": 2, "count": 4, "face": 5,
		"cups": {0: [5, 5, 2], 1: [1, 3, 4], 2: [5, 6, 6]}, "found": 4, "right": false, "losers": [0]}, "exactly four is true")
	eq(end.events[1], {"type": "loss", "player": 0, "charge": true, "die": false, "health": 2, "max_health": 3, "dice": 3, "out": false})
	ok(not r.is_on())
	eq([r.starter, r.turn], [0, -1], "whoever lost opens the next one")
	eq(r.shake().events, [{"type": "hand", "number": 2, "starter": 0, "dice": {0: 3, 1: 3, 2: 3}}])


func test_a_liar_pays() -> void:
	var r := dealt([[5, 5, 2], [1, 3, 4], [5, 6, 6]])
	r.play(0, bid(5, 5))
	var end := r.play(1, LIAR)
	eq([end.events[0].right, end.events[0].losers], [true, [0]])
	eq([r.health[0], r.health[1], r.starter], [2, 3, 0])


func test_what_is_refused_changes_nothing() -> void:
	var r := Round.new([0, 1, 2], 3, {"spot_on": "off"}, dice_of(4))
	eq(r.play(0, bid(1, 2)), {"why": Round.NO_HAND, "events": []}, "before the first hand")
	r.shake()
	eq(r.play(0, LIAR).why, Hand.NOTHING_TO_CALL)
	eq(r.play(0, SPOT_ON).why, Hand.NOTHING_TO_CALL)
	r.play(0, bid(3, 4))
	var before := [0, 1, 2].map(r.told)
	for t in [
		[0, bid(4, 4), Round.NOT_YOUR_TURN], [2, LIAR, Round.NOT_YOUR_TURN], [7, LIAR, Round.NOT_YOUR_TURN], [-1, LIAR, Round.NOT_YOUR_TURN],
		[1, bid(3, 4), Bids.TOO_LOW], [1, bid(1, 1), Bids.TOO_FEW_ONES], [1, bid(16, 4), Bids.TOO_MANY], [1, bid("5", 4), Bids.NOT_A_BID],
		[1, SPOT_ON, Round.NO_SPOT_ON], [1, {}, Hand.NOT_A_MOVE], [1, {"move": "peek"}, Hand.NOT_A_MOVE], [1, {"move": 3}, Hand.NOT_A_MOVE],
		[1, {"move": ["liar"]}, Hand.NOT_A_MOVE], [1, {"move": "bid"}, Bids.NOT_A_BID],
	]:
		eq(r.play(t[0], t[1]), {"why": t[2], "events": []}, str(t))
	eq(r.shake().why, Round.HAND_ON)
	eq([0, 1, 2].map(r.told), before)
	eq(r.turn, 1)


# --- What it costs --------------------------------------------------------------------------------------------

func test_a_charge_a_hand() -> void:
	eq(Stakes.after_losing("charge", 3, 5), {"health": 2, "dice": 5})
	eq(Stakes.after_losing("charge", 1, 5), {"health": 0, "dice": 0}, "out")
	eq(Stakes.after_regaining("charge", 2, 5, 3), {"health": 3, "dice": 5})
	eq(Stakes.after_regaining("charge", 3, 5, 3), {"health": 3, "dice": 5}, "never more than they started with")


func test_a_die_a_hand() -> void:
	eq(Stakes.after_losing("die", 2, 5), {"health": 2, "dice": 4})
	eq(Stakes.after_losing("die", 2, 1), {"health": 1, "dice": 5}, "out of dice: a charge, and new ones")
	eq(Stakes.after_losing("die", 1, 1), {"health": 0, "dice": 0}, "out of both")
	eq(Stakes.after_regaining("die", 2, 5, 3), {"health": 2, "dice": 5})
	eq(Stakes.after_regaining("die", 2, 3, 3), {"health": 2, "dice": 4}, "a die, not a charge")
	var r := dealt([[2], [3, 3], [4, 4]], {"cost": "die"}, 2)
	r.play(0, bid(1, 6))
	var end := r.play(1, LIAR)
	eq(end.events[1], {"type": "loss", "player": 0, "charge": true, "die": true, "health": 1, "max_health": 2, "dice": 5, "out": false})
	eq(r.shake().events[0].dice, {0: 5, 1: 2, 2: 2})


func test_a_charge_and_a_die() -> void:
	eq(Stakes.after_losing("both", 3, 5), {"health": 2, "dice": 4})
	eq(Stakes.after_losing("both", 2, 1), {"health": 1, "dice": 1}, "whoever has a charge has a die")
	eq(Stakes.after_losing("both", 1, 3), {"health": 0, "dice": 0})
	eq(Stakes.after_regaining("both", 1, 3, 4), {"health": 2, "dice": 4})


func test_settings() -> void:
	eq(Stakes.read({}), {"cost": "charge", "spot_on": "others"})
	eq(Stakes.read({"cost": "both", "spot_on": "others", "more": 1}), {"cost": "both", "spot_on": "others"})
	eq(Stakes.read({"cost": "a house", "spot_on": 3}), Stakes.USUAL, "nonsense")


func test_spot_on() -> void:
	var cups := [[5, 5, 2], [1, 3, 4], [5, 6, 6]]
	var r := dealt(cups, {"spot_on": "back"})
	r.health[1] = 1
	r.play(0, bid(4, 5))
	var end := r.play(1, SPOT_ON)
	eq(types(end), ["call", "regain"])
	eq([end.events[0].call, end.events[0].right, end.events[0].losers], ["spot_on", true, []])
	eq(end.events[1], {"type": "regain", "player": 1, "charge": true, "die": false, "health": 2, "max_health": 3, "dice": 3})
	eq(r.starter, 1, "nobody lost: whoever called opens")
	r = dealt(cups, {"spot_on": "back"})
	r.play(0, bid(4, 5))
	eq(types(r.play(1, SPOT_ON)), ["call"], "nothing to get back")
	r = dealt(cups, {"spot_on": "back"})
	r.play(0, bid(3, 5))
	end = r.play(1, SPOT_ON)
	eq([end.events[0].right, end.events[0].losers, r.health], [false, [1], {0: 3, 1: 2, 2: 3}], "there's one more")
	r = dealt(cups, {"spot_on": "others"})
	r.health[0] = 1
	r.play(0, bid(4, 5))
	end = r.play(1, SPOT_ON)
	eq([types(end), end.events[0].losers, r.health], [["call", "loss", "loss"], [2, 0], {0: 0, 1: 3, 2: 2}], "around the table, whoever bid it last")
	eq(r.shake().events[0].starter, 1, "they'd open the next hand, but they're out")
	r = dealt(cups, {"spot_on": "others"})
	r.play(0, bid(4, 5))
	r.play(1, SPOT_ON)
	eq(r.starter, 0, "they're not out: nobody can catch them first thing again")
	r = dealt(cups, {"spot_on": "others"}, 1)
	r.play(0, bid(4, 5))
	eq(types(r.play(1, SPOT_ON)), ["call", "loss", "loss", "round_won"], "everyone at once")


# --- Players going ---------------------------------------------------------------------------------------------

func test_someone_out_is_passed_over() -> void:
	var r := dealt([[2, 2], [3, 3], [4, 4], [6, 6]])
	r.health[0] = 1
	r.play(0, bid(2, 5))
	var end := r.play(1, LIAR)
	ok(event(end, "loss").out)
	eq(r.dice[0], 0)
	eq(r.shake().events[0], {"type": "hand", "number": 2, "starter": 1, "dice": {1: 2, 2: 2, 3: 2}}, "the next one opens")
	for s in [1, 2, 3]:
		eq(r.turn, s)
		r.play(s, bid(s, 2))
	eq(r.turn, 1, "around the empty seat")
	eq(r.play(0, LIAR).why, Round.NOT_YOUR_TURN)


func test_two_left() -> void:
	var r := dealt([[2, 2], [3, 3]], {}, 1)
	r.play(0, bid(1, 2))
	r.play(1, bid(2, 3))
	var end := r.play(0, LIAR)
	eq(types(end), ["call", "loss", "round_won"])
	eq(end.events[2], {"type": "round_won", "winner": 1, "health": 1, "max_health": 1})
	ok(r.is_over())
	eq([r.shake().why, r.play(1, LIAR).why, r.leave(1).why], [Round.ROUND_OVER, Round.ROUND_OVER, Round.NOT_PLAYING])


func test_leaving() -> void:
	var r := dealt([[2, 2], [3, 3], [4, 4]])
	r.play(0, bid(2, 5))
	var gone := r.leave(0)
	eq(gone.events, [{"type": "left", "player": 0, "called_off": true}], "nobody's dice are shown, nobody pays")
	eq([r.health, r.starter, r.is_on()], [{0: 0, 1: 3, 2: 3}, 1, false])
	eq(r.play(1, LIAR).why, Round.NO_HAND)
	eq(r.leave(0).why, Round.NOT_PLAYING, "once is enough")
	eq(r.leave(9).why, Round.NOT_PLAYING)
	eq(r.shake().events[0].dice, {1: 2, 2: 2})
	eq(r.leave(1).events, [{"type": "left", "player": 1, "called_off": true}, {"type": "round_won", "winner": 2, "health": 3, "max_health": 3}])


func test_leaving_between_hands() -> void:
	var r := dealt([[2, 2], [3, 3], [4, 4]])
	r.play(0, bid(2, 5))
	r.play(1, LIAR)
	eq(r.leave(2).events, [{"type": "left", "player": 2, "called_off": false}])
	eq(r.starter, 0, "still the one who lost")
	r.leave(0)
	ok(r.is_over())


func test_whoever_opened_opens_again_when_its_called_off() -> void:
	var r := Round.new([4, 0, 2], 3, {}, dice_of(2), 0)
	r.shake()
	eq(r.turn, 0, "asked for")
	r.play(0, bid(1, 2))
	eq(r.turn, 2, "in the order of the seats, not their numbers")
	r.leave(2)
	eq(r.shake().events[0].starter, 0)


# --- Secrets -------------------------------------------------------------------------------------------------------

func test_a_player_is_told_this_and_no_more() -> void:
	var r := dealt([[5, 5, 2], [1, 3, 4]], {}, 2)
	r.play(0, bid(2, 5))
	eq(r.told(1), {
		"you": 1, "mine": [1, 3, 4], "seats": [0, 1], "health": {0: 2, 1: 2}, "max_health": 2, "dice": {0: 3, 1: 3},
		"number": 1, "starter": 0, "turn": 1, "bids": [{"player": 0, "count": 2, "face": 5}], "rules": {"cost": "charge", "spot_on": "others"}})
	eq([r.told(-1).mine, r.told(5).mine], [[], []], "someone watching has no dice, and sees none")
	# What they got is theirs to scribble on.
	var told := r.told(1)
	told.mine[0] = 6
	told.bids[0].count = 9
	told.dice[0] = 0
	eq([r.told(1).mine, r.told(1).bids[0].count, r.told(1).dice[0]], [[1, 3, 4], 2, 3])


## Whatever is under the others' cups, a player is told the same, at any moment of any round.
func test_the_others_dice_make_no_difference_to_what_a_player_is_told() -> void:
	var rng := dice_of(6)
	var looks := 0
	for cost in Stakes.COSTS:
		for spot_on in Stakes.SPOT_ONS:
			var r := Round.new(range(4), 2 if cost != "die" else 1, {"cost": cost, "spot_on": spot_on}, rng)
			var bot := Bot.new("reckless", rng)
			var steps := 0
			while not r.is_over() and steps < 5000: # broken rules should fail here, not hang
				steps += 1
				if not r.is_on():
					r.shake()
				else:
					r.play(r.turn, bot.move(r.told(r.turn)))
				var cups: Dictionary = r._hand._cups
				for s in [0, 1, 2, 3, -1]:
					var told := r.told(s)
					r._hand._cups = _reshaken(cups, s, rng)
					looks += 1
					if r.told(s) != told:
						ok(false, "%s, %s: seat %d can tell" % [cost, spot_on, s])
					r._hand._cups = cups
	ok(looks > 2000, "looked %d times" % looks)


## And everyone hears the same, until someone calls: the same moves with other dice, side by side.
func test_the_dice_dont_show_in_what_happens_before_a_call() -> void:
	var rng := dice_of(8)
	for i in 60:
		var one := Round.new(range(4), 3, {"spot_on": "back"}, dice_of(i))
		var other := Round.new(range(4), 3, {"spot_on": "back"}, dice_of(1000 + i))
		eq(one.shake(), other.shake())
		ok(one._hand._cups != other._hand._cups, "or this shows nothing")
		for step in 6:
			var open := Bids.open(one._hand.standing(), 20)
			var picked: Dictionary = open[rng.randi_range(0, mini(12, open.size() - 1))]
			for move in [bid(picked.count + 40, 2), SPOT_ON if step == 0 else bid(1, 2), bid(picked.count, picked.face)]:
				eq(one.play(one.turn, move), other.play(other.turn, move), "%s" % move)
			eq(one.told(-1), other.told(-1), "to someone watching")
		eq(one.leave(i % 4), other.leave(i % 4), "called off: they're never shown")


func _reshaken(cups: Dictionary, but: int, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for s in cups:
		out[s] = cups[s] if s == but else cups[s].map(func(_d): return rng.randi_range(1, 6))
	return out


# --- Odds ------------------------------------------------------------------------------------------------------------

func test_odds() -> void:
	near(Odds.chance(1, 5, [2], 2), 1.0 / 3.0, "a five or a one")
	near(Odds.chance(1, 1, [2], 2), 1.0 / 6.0, "only a one")
	eq(Odds.chance(3, 5, [5, 1, 5, 2, 2], 20), 1.0, "you're holding them")
	eq(Odds.chance(17, 5, [2, 2, 3, 3, 4], 20), 0.0, "fifteen others, sixteen isn't possible")
	near(Odds.chance(16, 5, [5, 2, 3, 3, 4], 20), pow(1.0 / 3.0, 15), "all of them", 1e-9)
	near(Odds.exactly(2, 5, [5, 1], 4), 4.0 / 9.0, "neither of the others")
	eq([Odds.exactly(1, 5, [5, 1], 4), Odds.exactly(5, 5, [5, 1], 4)], [0.0, 0.0], "too many already, or never enough")
	eq([Odds.chance(1, 5, [2], 1), Odds.chance(1, 2, [2], 1)], [0.0, 1.0], "nobody else has dice")


func test_odds_against_every_way_the_dice_can_fall() -> void:
	var mine := [4, 1]
	for face in [4, 6, 1]:
		var ways := [0, 0, 0, 0, 0, 0]
		for i in 216:
			ways[Bids.matching(mine + [i % 6 + 1, i / 6 % 6 + 1, i / 36 + 1], face)] += 1
		for count in range(1, 6):
			near(Odds.exactly(count, face, mine, 5), ways[count] / 216.0, "exactly %d of %d" % [count, face])
			near(Odds.chance(count, face, mine, 5), ways.slice(count).reduce(func(a, b): return a + b) / 216.0, "%d of %d" % [count, face])


# --- The bot ------------------------------------------------------------------------------------------------------------

func test_bots_play_by_the_rules_and_rounds_end() -> void:
	var rng := dice_of(11)
	for cost in Stakes.COSTS:
		for spot_on in Stakes.SPOT_ONS:
			for players in [2, 3, 4]:
				var r := Round.new(range(players), 2, {"cost": cost, "spot_on": spot_on}, rng)
				var bots := range(players).map(func(s): return Bot.new(Bot.STYLES.keys()[s % 3], rng))
				var moves := 0
				while not r.is_over() and moves < 5000:
					moves += 1
					r.shake()
					while r.is_on() and moves < 5000:
						moves += 1
						var move: Dictionary = bots[r.turn].move(r.told(r.turn))
						var why: String = r.play(r.turn, move).why
						if why != "":
							ok(false, "%s: %s" % [move, why])
							return
				ok(r.is_over(), "%s, %s, %d players" % [cost, spot_on, players])


func test_bots_know_what_they_have() -> void:
	var bot := Bot.new("careful", dice_of(12))
	var r := dealt([[2, 2, 2, 2, 2], [3, 3, 4, 4, 6]])
	r.play(0, bid(9, 5))
	eq(bot.move(r.told(1)), LIAR, "not with none of their own")
	r = dealt([[2, 2, 2, 2, 2], [1, 1, 5, 5, 5]])
	r.play(0, bid(5, 5))
	for i in 20:
		eq(bot.move(r.told(1)).move, "bid", "it has all five")


func test_a_bot_beats_someone_who_does_anything() -> void:
	var rng := dice_of(13)
	var won := 0
	for i in 100:
		var r := Round.new([0, 1], 3, {}, rng, i % 2)
		var bot := Bot.new("normal", rng)
		var moves := 0
		while not r.is_over() and moves < 5000:
			r.shake()
			moves += 1
			while r.is_on() and moves < 5000:
				moves += 1
				var move := bot.move(r.told(0))
				if r.turn == 1:
					var open := Bids.open(r._hand.standing(), 10)
					var pick := rng.randi_range(-1, mini(5, open.size() - 1))
					move = LIAR if pick < 0 and r.told(1).bids else bid(open[maxi(pick, 0)].count, open[maxi(pick, 0)].face)
				r.play(r.turn, move)
		won += int(r.health[0] > 0)
	ok(won > 75, "won %d of 100" % won)


func test_bots_bluff_sometimes() -> void:
	var rng := dice_of(14)
	var none := {}
	for style in ["careful", "reckless"]:
		var bot := Bot.new(style, rng)
		none[style] = 0
		for i in 400:
			var r := Round.new(range(3), 3, {}, rng)
			r.shake()
			var move := bot.move(r.told(0))
			none[style] += int(Bids.matching(r.told(0).mine, move.face) < 2)
	ok(none.careful > 0 and none.careful < 100, "opens on next to nothing, careful: %d of 400" % none.careful)
	ok(none.reckless > none.careful, "and reckless: %d" % none.reckless)
