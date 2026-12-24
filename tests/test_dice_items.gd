## The items of Liar's Dice: what they do (rules/item_round.gd), what each player's machine hears of it
## (item_seen.gd) and the bot that uses them (item_bot.gd).
extends "res://tests/test_case.gd"

const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")
const Bot = preload("res://mod/modes/liars_dice/rules/item_bot.gd")
const Items = preload("res://mod/modes/liars_dice/items/catalog.gd")
const ItemRound = preload("res://mod/modes/liars_dice/rules/item_round.gd")
const PlainBot = preload("res://mod/modes/liars_dice/rules/bot.gd")
const Round = preload("res://mod/modes/liars_dice/rules/round.gd")
const Seen = preload("res://mod/modes/liars_dice/rules/item_seen.gd")

const LIAR := {"move": "liar"}
const PEEPHOLE := Items.PEEPHOLE
const FOOT := Items.RABBITS_FOOT
const PLIERS := Items.PLIERS


func rng_of(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng


func bid(count, face) -> Dictionary:
	return {"move": "bid", "count": count, "face": face}


## A round with a hand on the table: these are the cups, and everyone has one of each item.
func dealt(cups: Array, charges := 3, rng_seed := 1) -> ItemRound:
	var r := ItemRound.new(range(cups.size()), charges, {}, rng_of(rng_seed))
	for s in cups.size():
		r.dice[s] = cups[s].size()
		r.items[s] = Items.keys()
	r.shake()
	for s in cups.size():
		r._hand._cups[s] = cups[s].duplicate()
	return r


func test_the_catalog() -> void:
	eq(Items.keys(), [PEEPHOLE, FOOT, PLIERS])
	for item in Items.CATALOG:
		eq(item.description.split("\n").size(), 2, "%s: two lines" % item.key)
	eq([Items.spec("a gun"), Items.spec(3), Items.spec(null)], [{}, {}, {}])


# --- What they do ---------------------------------------------------------------------------------------------------

func test_the_peephole_shows_one_die_to_whoever_looks() -> void:
	var shown := {}
	for i in 60:
		var r := dealt([[2, 2, 3], [1, 4, 6], [5, 5, 5]], 3, i)
		var done := r.use(0, PEEPHOLE, 1)
		eq(done.why, "")
		eq(done.secrets.keys(), [0], "nobody else hears about it, and not the one they looked at")
		var saw: Dictionary = done.secrets[0].saw
		eq(saw.keys(), ["player", "value"], "not which one it is")
		eq(saw.player, 1)
		shown[saw.value] = true
		eq(r.told(0).saw, [saw])
		eq([r.told(1).saw, r.told(2).saw, r.told(-1).saw], [[], [], []])
		eq(done.events, [{
			"type": "item", "player": 0, "item": PEEPHOLE, "target": 1, "dice": {0: 3, 1: 3, 2: 3},
			"items": {0: [FOOT, PLIERS], 1: Items.keys(), 2: Items.keys()}}], "that they looked, and no more")
		eq([r.turn, r.told(1).mine], [0, [1, 4, 6]], "it's still their turn, and nothing's changed")
	var values := shown.keys()
	values.sort()
	eq(values, [1, 4, 6], "any of them")


func test_the_foot_rolls_all_of_them_again() -> void:
	var r := dealt([[2, 2, 3, 3, 4], [5, 5, 5, 5, 5]])
	r.play(0, bid(3, 5))
	r.use(1, PEEPHOLE, 0)
	r.play(1, bid(4, 5))
	eq(r.told(1).saw.size(), 1)
	var done := r.use(0, FOOT)
	eq(done.why, "")
	eq([done.events[0].target, done.events[0].dice], [0, {0: 5, 1: 5}])
	eq(done.secrets.keys(), [0])
	eq([done.secrets[0].mine, r.told(0).mine.size()], [r.told(0).mine, 5])
	eq(r.told(1).mine, [5, 5, 5, 5, 5], "only theirs")
	eq(r.told(1).saw, [], "what was seen under that cup is gone")
	eq(r.told(0).bids.size(), 2, "the bids stand")
	var seen := [0, 0, 0, 0, 0, 0]
	for i in 300:
		var again := dealt([[2, 2, 3, 3, 4], [5, 5, 5, 5, 5]], 3, i)
		for d in again.use(0, FOOT).secrets[0].mine:
			seen[d - 1] += 1
	ok(seen.min() > 200 and seen.max() < 300, "fair dice: %s" % [seen])


func test_the_pliers_take_one_out_of_the_hand() -> void:
	var gone := {}
	for i in 60:
		var r := dealt([[2, 2], [1, 4, 6], [5, 5]], 3, i)
		r.play(0, bid(5, 5))
		var done := r.use(1, PLIERS, 2)
		eq(done.why, "")
		eq([done.secrets.keys(), done.secrets[2]], [[2], {"mine": [5]}], "only its owner hears what's left")
		eq(done.events[0].dice, {0: 2, 1: 3, 2: 1})
		eq([r.told(0).dice, r.told(2).mine], [{0: 2, 1: 3, 2: 1}, [5]])
		eq(r.play(1, bid(7, 5)).why, Bids.TOO_MANY, "there are six now")
		var end := r.play(1, LIAR)
		eq([end.events[0].found, end.events[0].cups, end.events[0].losers], [2, {0: [2, 2], 1: [1, 4, 6], 2: [5]}, [0]], "it doesn't count, and nobody's shown it")
		eq(r.shake().events[0].dice, {0: 2, 1: 3, 2: 2}, "the next hand has all of them again")
		var other := dealt([[2, 2], [1, 4, 6]], 3, i)
		var left: Array = other.use(0, PLIERS, 1).secrets[1].mine
		gone[[1, 4, 6].filter(func(d): return not d in left)[0]] = true
	eq(gone.size(), 3, "any of them")


func test_what_cant_be_used() -> void:
	var r := dealt([[2, 2], [3, 3], [4]])
	eq(ItemRound.new([0, 1], 2, {}, rng_of(1)).use(0, FOOT).why, Round.NO_HAND)
	r.items[0] = [PEEPHOLE, PLIERS]
	for t in [
		[1, FOOT, -1, Round.NOT_YOUR_TURN], [7, FOOT, -1, Round.NOT_YOUR_TURN], [-1, FOOT, -1, Round.NOT_YOUR_TURN],
		[0, FOOT, -1, ItemRound.NOT_YOURS], [0, "a gun", 1, ItemRound.NOT_YOURS], [0, 3, 1, ItemRound.NOT_YOURS], [0, null, 1, ItemRound.NOT_YOURS],
		[0, {}, 1, ItemRound.NOT_YOURS], [0, [PEEPHOLE], 1, ItemRound.NOT_YOURS],
		[0, PEEPHOLE, 0, Items.WHOSE], [0, PEEPHOLE, -1, Items.WHOSE], [0, PEEPHOLE, 9, Items.WHOSE], [0, PEEPHOLE, "1", Items.WHOSE],
		[0, PEEPHOLE, null, Items.WHOSE], [0, PEEPHOLE, 1.0, Items.WHOSE], [0, PEEPHOLE, [1], Items.WHOSE],
		[0, PLIERS, 2, Items.THEIR_LAST],
	]:
		var before := [0, 1, 2].map(r.told)
		eq(r.use(t[0], t[1], t[2]), {"why": t[3], "events": [], "secrets": {}}, str(t))
		eq([0, 1, 2].map(r.told), before, "and nothing's changed")
	r.health[1] = 0
	eq(r.use(0, PEEPHOLE, 1).why, Items.WHOSE, "they're out")


func test_one_a_turn() -> void:
	var r := dealt([[2, 2, 4], [3, 3, 4]])
	eq([r.use(0, PEEPHOLE, 1).why, r.told(0).used], ["", true])
	eq(r.use(0, FOOT).why, ItemRound.ONE_A_TURN)
	eq(r.play(0, bid(1, 9)).why, Bids.NOT_A_BID)
	eq(r.use(0, FOOT).why, ItemRound.ONE_A_TURN, "a move that was refused isn't one")
	r.play(0, bid(1, 2))
	eq([r.use(1, FOOT).why, r.use(1, PLIERS, 0).why], ["", ItemRound.ONE_A_TURN])
	r.play(1, bid(2, 2))
	eq(r.use(0, PEEPHOLE, 1).why, ItemRound.NOT_YOURS, "it's gone")
	eq(r.use(0, FOOT).why, "", "but it's another turn")


## Otherwise there'd be a call that can't be wrong.
func test_the_pliers_cant_make_a_bid_impossible() -> void:
	var r := dealt([[2, 2], [3, 3]])
	r.play(0, bid(4, 5))
	eq(r.use(1, PLIERS, 0).why, Items.NEEDS_THEM_ALL)
	r = dealt([[2, 2], [3, 3]])
	r.play(0, bid(3, 5))
	eq(r.use(1, PLIERS, 0).why, "", "three of three is still possible")


## Whatever anyone uses on the first bid of a hand, calling it can still go either way.
func test_no_item_makes_the_first_call_safe() -> void:
	for players in [2, 3, 4]:
		for key in Items.keys():
			var right := 0
			var all := 0
			for i in 400:
				var r := ItemRound.new(range(players), 2, {}, rng_of(i * 7 + players))
				r.shake()
				r.items[1] = [key]
				# What they have themselves, and what they can expect of the others: about even.
				var face := 2 + i % 5
				r.play(0, bid(Bids.matching(r.told(0).mine, face) + ceili((players - 1) * 5 / 3.0), face))
				if r._hand.standing().count >= r._hand.on_table:
					continue
				r.use(1, key, 0)
				all += 1
				right += int(r.play(1, LIAR).events[0].right)
			ok(right > all * 0.1 and right < all * 0.9, "%s with %d players: right %d of %d times" % [key, players, right, all])


# --- Who gets one, and when -----------------------------------------------------------------------------------------

func test_everyone_gets_one_and_the_loser_another() -> void:
	var r := ItemRound.new([0, 1, 2], 2, {}, rng_of(3))
	var first := r.hand_out()
	eq([first.why, first.events.size(), first.events[0].type], ["", 1, "given"])
	for s in [0, 1, 2]:
		eq([r.items[s].size(), first.events[0].given[s]], [1, r.items[s]])
	eq(first.events[0].items, r.items)
	r.shake()
	eq(r.hand_out().why, Round.HAND_ON)
	r.play(0, bid(15, 2))
	r.play(1, LIAR)
	var second := r.hand_out()
	eq([second.events[0].given.keys(), r.items[0].size(), r.items[1].size()], [[0], 2, 1], "whoever lost")
	ok(r.items[0][0] != r.items[0][1], "never two the same")
	eq(r.hand_out().events, [], "once")
	r.shake()
	r.play(0, bid(15, 2))
	r.play(1, LIAR)
	eq([r.items[0], r.told(1).items[0]], [[], []], "out, and their things with them")
	eq(r.hand_out().events, [], "nothing for someone who's out")
	r.shake()
	r.play(1, bid(10, 2))
	r.play(2, LIAR)
	r.items[1] = [PEEPHOLE, FOOT]
	eq(r.hand_out().events, [], "two is all there's room for")
	r.shake()
	r.play(1, bid(10, 2))
	r.play(2, LIAR)
	eq(r.hand_out().why, Round.ROUND_OVER)


func test_other_ways_to_hand_them_out() -> void:
	var r := ItemRound.new([0, 1], 9, {}, rng_of(3))
	r.handout = {"start": 0, "every": 2, "loser": 0}
	r.kinds = [PLIERS]
	var got := []
	for i in 6:
		got.append(r.hand_out().events.size())
		r.items = {0: [], 1: []}
		r.shake()
		r.play(r.turn, bid(10, 2))
		r.play(r.turn, LIAR)
	eq(got, [0, 0, 1, 0, 1, 0], "before every second hand")
	r.items = {0: [PLIERS], 1: []}
	r.hand_out()
	eq(r.items, {0: [PLIERS], 1: [PLIERS]}, "there's only the one kind, and they have it")


func test_leaving() -> void:
	var r := dealt([[2, 2], [3, 3], [4, 4]])
	r.use(0, PEEPHOLE, 1)
	r.leave(1)
	eq([r.items[1], r.told(0).saw, r.told(0).used], [[], [], false], "that hand's called off")
	r.hand_out()
	r.shake()
	eq(r.use(r.turn, FOOT).why, "")


# --- Secrets ----------------------------------------------------------------------------------------------------------

## As in test_liars_dice.gd: whatever is under the others' cups, a player is told the same. What they saw through a peephole
## is all they have more, and it doesn't change when the dice do.
func test_the_others_dice_make_no_difference_to_what_a_player_is_told() -> void:
	var rng := rng_of(6)
	var looks := 0
	for i in 12:
		var r := ItemRound.new(range(4), 2, {}, rng)
		r.handout = {"start": 1, "every": 1, "loser": 0}
		var bot := Bot.new("reckless", rng)
		while not r.is_over():
			if not r.is_on():
				r.hand_out()
				r.shake()
			else:
				var pick := bot.item(r.told(r.turn))
				if not pick.is_empty():
					r.use(r.turn, pick.item, pick.target)
					_nobody_can_tell(r, rng)
				r.play(r.turn, bot.move(r.told(r.turn)))
			_nobody_can_tell(r, rng)
			looks += 5
	ok(looks > 500, "looked %d times" % looks)


func _nobody_can_tell(r: ItemRound, rng: RandomNumberGenerator) -> void:
	var cups: Dictionary = r._hand._cups
	for s in [0, 1, 2, 3, -1]:
		var told := r.told(s)
		var other := {}
		for c in cups:
			other[c] = cups[c] if c == s else cups[c].map(func(_d): return rng.randi_range(1, 6))
		r._hand._cups = other
		if r.told(s) != told:
			ok(false, "seat %d can tell" % s)
		r._hand._cups = cups


## The same moves with other dice, side by side: everyone hears the same, and a secret only goes to who it's for.
func test_the_dice_dont_show_in_what_everyone_hears() -> void:
	for i in 40:
		for key in Items.keys():
			var one := dealt([[1, 2, 3], [1, 1, 1], [2, 4, 6]], 3, i)
			var other := dealt([[6, 6, 6], [5, 5, 5], [3, 3, 4]], 3, i + 500)
			for r in [one, other]:
				r.play(0, bid(2, 3))
			var a := one.use(1, key, 0)
			var b := other.use(1, key, 0)
			eq(a.events, b.events, key)
			eq([a.secrets.keys(), b.secrets.keys()], [[0 if key == PLIERS else 1], [0 if key == PLIERS else 1]], key)
			eq(one.told(-1), other.told(-1), "%s, to someone watching" % key)
			eq(one.play(1, bid(3, 3)), other.play(1, bid(3, 3)), key)


## What each machine makes of it is what the host would tell it.
func test_every_machine_keeps_up() -> void:
	var rng := rng_of(12)
	var used := {}
	for i in 15:
		var r := ItemRound.new(range(3), 2, {}, rng)
		var bot := Bot.new("normal", rng)
		var seats := [0, 1, 2, -1].map(func(s): return Seen.new(s))
		while not r.is_over():
			for e in r.hand_out().events:
				for s in seats:
					s.items = e.items
			for e in r.shake().events:
				for s in seats:
					s.hear(e, r.turn, r.told(s.me).mine)
			while r.is_on():
				var pick := bot.item(r.told(r.turn))
				if not pick.is_empty():
					used[pick.item] = true
					var done := r.use(r.turn, pick.item, pick.target)
					for s in seats:
						s.hear_item(done.events[0], done.secrets.get(s.me, {}))
						_same(s, r)
				for e in r.play(r.turn, bot.move(r.told(r.turn))).events:
					for s in seats:
						s.hear(e, r.turn)
				if r.is_on():
					for s in seats:
						_same(s, r)
	eq(used.size(), 3, "all of them were used")


func _same(seen: Seen, r: ItemRound) -> void:
	var told := r.told(seen.me)
	eq([seen.mine, seen.dice, seen.saw, seen.turn], [told.mine, _in_hand(told.dice), told.saw, told.turn], "seat %d" % seen.me)


func _in_hand(dice: Dictionary) -> Dictionary:
	var out := {}
	for s in dice:
		if dice[s] > 0:
			out[s] = dice[s]
	return out


# --- Without them --------------------------------------------------------------------------------------------------------

## Nothing changes while there are none: move for move the round and the bot everyone plays now.
func test_without_items_its_the_same_game() -> void:
	for i in 20:
		var a := rng_of(i)
		var b := rng_of(i)
		var plain := Round.new(range(4), 2, {}, a)
		var ours := ItemRound.new(range(4), 2, {}, b)
		ours.handout = {"start": 0, "every": 0, "loser": 0}
		var plain_bot := PlainBot.new("normal", a)
		var our_bot := Bot.new("normal", b)
		while not plain.is_over():
			eq(ours.hand_out().events, [])
			eq(plain.shake(), ours.shake())
			while plain.is_on():
				var told := ours.told(ours.turn)
				eq(our_bot.item(told), {})
				var one := plain.play(plain.turn, plain_bot.move(plain.told(plain.turn)))
				var other := ours.play(ours.turn, our_bot.move(told))
				eq(one, other)
				if one != other:
					return
		eq(plain.health, ours.health)


# --- The bot ------------------------------------------------------------------------------------------------------------

func test_the_bot_uses_them_by_the_rules() -> void:
	var rng := rng_of(21)
	for players in [2, 3, 4]:
		for style in Bot.STYLES:
			var r := ItemRound.new(range(players), 2, {}, rng)
			var bot := Bot.new(style, rng)
			while not r.is_over():
				r.hand_out()
				r.shake()
				while r.is_on():
					var pick := bot.item(r.told(r.turn))
					if not pick.is_empty() and r._hand.standing().get("count", 0) < r._hand.on_table:
						eq(r.use(r.turn, pick.item, pick.target).why, "", str(pick))
						eq(bot.item(r.told(r.turn)), {}, "one a turn")
					eq(r.play(r.turn, bot.move(r.told(r.turn))).why, "")


func test_the_bot_counts_what_it_saw() -> void:
	var told := dealt([[2, 2, 3], [5, 5, 5]]).told(0)
	eq(Bot._with_what_it_saw(told), told)
	told.saw = [{"player": 1, "value": 5}]
	var then := Bot._with_what_it_saw(told)
	eq([then.mine, then.dice, told.mine], [[2, 2, 3, 5], {0: 4, 1: 2}, [2, 2, 3]])
	for said in [0, 1, 4]:
		var bot := Bot.new("normal", rng_of(1))
		near(range(1, 7).reduce(func(sum, v): return sum + bot._chance_of(v, said), 0.0), 1.0, "it's one of the six")
