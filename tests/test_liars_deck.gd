## Liar's Deck's rules (modes/liars_deck/rules): what can be played, what a call does, and whose gun goes off.
extends "res://tests/test_case.gd"

const Bot = preload("res://mod/modes/liars_deck/rules/bot.gd")
const Cards = preload("res://mod/modes/liars_deck/rules/cards.gd")
const Guns = preload("res://mod/modes/liars_deck/rules/guns.gd")
const Hand = preload("res://mod/modes/liars_deck/rules/hand.gd")
const Round = preload("res://mod/modes/liars_deck/rules/round.gd")
const Seen = preload("res://mod/modes/liars_deck/rules/seen.gd")

const LIAR := {"move": "liar"}
const A := Cards.ACE
const K := Cards.KING
const Q := Cards.QUEEN
const J := Cards.JOKER
const C := Cards.CHAOS
const M := Cards.MASTER
const NEVER := 99 # a live that isn't coming


func rng_of(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng


func cards(which) -> Dictionary:
	return {"move": "play", "cards": which}


func aim(at) -> Dictionary:
	return {"move": "aim", "at": at}


## A round with kings asked for and these hands dealt, seat 0 first. No gun goes off unless `live` says at which pull.
func dealt(hands: Array, live := {}, charges := 1) -> Round:
	var r := Round.new(range(hands.size()), charges, rng_of(1))
	r.deal()
	r._hand.rank = K
	for s in hands.size():
		r._hand._hands[s] = hands[s].duplicate()
		r.guns._live_at[s] = live.get(s, NEVER)
	return r


func types(answer: Dictionary) -> Array:
	return answer.events.map(func(e): return e.type)


func event(answer: Dictionary, type: String) -> Dictionary:
	for e in answer.events:
		if e.type == type:
			return e
	return {}


# --- Playing ----------------------------------------------------------------------------------------------------

func test_a_hand_is_dealt() -> void:
	for seed in 30:
		var r := Round.new([0, 1, 2, 3], 1, rng_of(seed), 2)
		var e := event(r.deal(), "hand")
		eq([e.number, e.starter, r.turn], [1, 2, 2])
		ok(e.rank in Cards.RANKS, "it's about a rank")
		eq(e.cards, {0: 5, 1: 5, 2: 5, 3: 5})
		var all := []
		for s in 4:
			all.append_array(r._hand.own(s))
		for v in Cards.NAMES:
			ok(all.count(v) <= Cards.deck().count(v), "no more %s than there are" % Cards.NAMES[v])
		eq(r.deal().why, Round.HAND_ON)


func test_what_can_be_played() -> void:
	var r := dealt([[K, A, C, M, J], [K, K, K, K, K]])
	for t in [[[], Hand.HOW_MANY], [[0, 1, 4, 2], Hand.HOW_MANY], [null, Hand.HOW_MANY], ["01", Hand.HOW_MANY],
			[[5], Hand.NOT_YOURS], [[-1], Hand.NOT_YOURS], [[0, 0], Hand.NOT_YOURS], [[0.0], Hand.NOT_YOURS], [["0"], Hand.NOT_YOURS],
			[[2, 0], Hand.ON_ITS_OWN], [[1, 3], Hand.ON_ITS_OWN], [[2, 3], Hand.ON_ITS_OWN]]:
		eq(r.play(0, cards(t[0])).why, t[1], str(t[0]))
	eq(r.play(1, cards([0])).why, Round.NOT_YOUR_TURN)
	eq(r.play(0, LIAR).why, Hand.NOTHING_TO_CALL)
	for junk in [{}, {"move": 3}, {"move": "fold"}, {"move": null}]:
		eq(r.play(0, junk).why, Hand.NOT_A_MOVE, str(junk))
	eq(r.play(0, aim(1)).why, Round.NOT_SHOOTING)
	var e := event(r.play(0, cards([4, 1])), "play")
	eq(e, {"type": "play", "player": 0, "count": 2, "which": [4, 1], "left": 3}, "and nobody hears which they were")
	eq(r._hand.own(0), [K, C, M])
	eq(r.turn, 1)


func test_whoever_has_no_cards_is_passed_by() -> void:
	var r := dealt([[K, A], [A], [Q]])
	r.play(0, cards([0]))
	r.play(1, cards([0]))
	r.play(2, cards([0]))
	eq(r.turn, 0, "the only one with cards")
	eq(r.play(0, cards([0])).why, Hand.MUST_CALL)
	eq(event(r.play(0, LIAR), "call").player, 2)


# --- Calling ----------------------------------------------------------------------------------------------------

func test_what_a_call_turns_up() -> void:
	for t in [[[K], "true"], [[K, J, K], "true"], [[J], "true"], [[A], "lie"], [[K, Q], "lie"], [[C], "chaos"], [[M], "master"]]:
		var r := dealt([t[0], [A, A], [A, A]])
		r.play(0, cards(range(t[0].size())))
		var e := event(r.play(1, LIAR), "call")
		eq([e.verdict, e.cards, e.caller, e.player, e.count], [t[1], t[0], 1, 0, t[0].size()])
		eq(e.shooters, {"true": [1], "lie": [0], "master": [0], "chaos": [1, 2, 0]}[t[1]], t[1])
		eq(e.aiming, t[1] in ["chaos", "master"])
		eq(r.turn, -1)
		ok(r.is_on(), "until the shots are fired")


func test_whoever_was_wrong_pulls_on_themselves() -> void:
	var r := dealt([[A, A], [A, A], [A, A]], {0: 1})
	r.play(0, cards([0]))
	r.play(1, LIAR)
	eq(r.pull(1).why, Round.NOT_SHOOTING, "they were right")
	eq(r.play(0, aim(1)).why, Round.NOT_SHOOTING, "at themselves, not at anyone else")
	eq(event(r.pull(0), "shots").shots, [{"shooter": 0, "target": 0, "live": false, "one_in": 6}])
	eq([r.starter, r.guns.clicks[0], r.health[0]], [0, 1, 1], "a click, and they open the next hand")
	eq(r.pull(0).why, Round.NOT_SHOOTING, "once")
	r.deal()
	r._hand.rank = K
	r._hand._hands[0] = [A]
	r.play(0, cards([0]))
	r.play(1, LIAR)
	eq(event(r.pull(0), "shots").shots, [{"shooter": 0, "target": 0, "live": true, "one_in": 5}], "their own gun, still where it was")
	eq([r.health[0], r.guns.clicks[0]], [0, 0], "loaded again")
	eq(event(r.deal(), "hand").starter, 1, "the next one opens")


func test_the_master_picks() -> void:
	var r := dealt([[M, A], [A, A], [A, A], [A, A]], {0: 0})
	r.play(0, cards([0]))
	r.play(1, LIAR)
	eq(r.aiming, [0])
	eq(r.play(1, aim(0)).why, Round.NOT_SHOOTING)
	for nobody in [0, 7, -1, null, "2", 2.0]:
		eq(r.play(0, aim(nobody)).why, Round.NOT_THEM, str(nobody))
	var done := r.play(0, aim(2))
	eq(types(done), ["aimed", "shots"])
	eq(event(done, "shots").shots, [{"shooter": 0, "target": 2, "live": true, "one_in": 6}])
	eq([r.health[2], r.starter, r.is_on()], [0, 1, false], "whoever called opens the next one")


func test_chaos_is_everyone_at_once() -> void:
	var r := dealt([[C, A], [A, A], [A, A], [A, A]], {0: 0, 1: 0, 3: 0})
	r.play(0, cards([0]))
	r.play(1, LIAR)
	var said := r.play(0, aim(1))
	eq(said.events, [{"type": "aimed", "player": 0}], "not at who")
	ok(not JSON.stringify(r.told(1)).contains("aims"), "nor in what they're told")
	eq(r.play(0, aim(2)).why, Round.NOT_SHOOTING, "and no changing it")
	r.play(3, aim(0))
	r.play(2, aim(1))
	var done := r.play(1, aim(0))
	eq(types(done), ["aimed", "shots"])
	eq(event(done, "shots").shots.map(func(s): return [s.shooter, s.target, s.live]), [[0, 1, true], [3, 0, true], [2, 1, false], [1, 0, true]])
	eq(r.health, {0: 0, 1: 0, 2: 1, 3: 1}, "whoever was shot still got theirs off")
	eq(event(r.deal(), "hand").starter, 2)


func test_two_hits_are_no_worse_than_one() -> void:
	var r := dealt([[C, A], [A, A], [A, A]], {1: 0, 2: 0}, 2)
	r.play(0, cards([0]))
	r.play(1, LIAR)
	r.play(0, aim(1))
	r.play(1, aim(0))
	r.play(2, aim(0))
	eq(r.health, {0: 1, 1: 2, 2: 2})


func test_nobody_wins_if_theyre_all_dead() -> void:
	var r := dealt([[C, A], [A, A]], {0: 0, 1: 0})
	r.play(0, cards([0]))
	r.play(1, LIAR)
	r.play(0, aim(1))
	var done := r.play(1, aim(0))
	eq(event(done, "round_won"), {"type": "round_won", "winner": -1, "health": 0, "max_health": 1})
	ok(r.is_over())
	eq(r.deal().why, Round.ROUND_OVER)


func test_someone_leaves() -> void:
	var r := dealt([[C, A], [A, A], [A, A]])
	r.play(0, cards([0]))
	r.play(1, LIAR)
	r.play(0, aim(2))
	eq(types(r.leave(2)), ["left"], "in the middle of it")
	eq([r.is_on(), r.aiming, r.turn], [false, [], -1])
	eq(r.leave(2).why, Round.NOT_PLAYING)
	eq(event(r.deal(), "hand").cards, {0: 5, 1: 5})
	eq(event(r.leave(0), "round_won").winner, 1)


# --- The guns ---------------------------------------------------------------------------------------------------

func test_one_live_in_six() -> void:
	var guns := Guns.new([0], rng_of(3))
	var at := {}
	for i in 6000:
		var n := 1
		while not guns.pull(0):
			n += 1
		at[n] = at.get(n, 0) + 1
		eq(guns.clicks[0], 0)
	for n in range(1, 7):
		near(at[n] / 6000.0, 1 / 6.0, "pull %d" % n, 0.02)
	eq(at.size(), 6, "never later than the sixth")


# --- What players know --------------------------------------------------------------------------------------------

## Nobody else's cards, nor where a live is, in anything that goes out before they're turned over.
func test_nothing_leaks() -> void:
	for seed in 40:
		var rng := rng_of(seed)
		var r := Round.new([0, 1, 2, 3], 1, rng)
		var bots := range(4).map(func(_s): return Bot.new("reckless", rng))
		var seen := range(4).map(func(s): return Seen.new(s))
		while not r.is_over():
			var dealt_now := r.deal()
			for s in 4:
				seen[s].hear(dealt_now.events[0], r.turn, r.told(s).mine)
			while r.is_on():
				var who: int = r.aiming[0] if not r.aiming.is_empty() else r.turn
				var done := r.play(who, bots[who].move(r.told(who))) if r._pays < 0 else r.pull(r._pays)
				eq(done.why, "", "a bot's move")
				for e in done.events:
					if e.type == "play":
						eq(e.keys(), ["type", "player", "count", "which", "left"])
					elif e.type == "aimed":
						eq(e.keys(), ["type", "player"])
					for s in 4:
						seen[s].hear(e, r.turn)
				if done.why != "":
					return
				for s in r.in_play():
					var told := r.told(s)
					eq(told.keys(), ["you", "mine", "seats", "health", "max_health", "number", "starter", "turn", "rank", "cards", "plays", "clicks", "aiming"])
					if r.is_on():
						eq(seen[s].mine, told.mine, "their screen has the same cards")
						eq([seen[s].cards, seen[s].plays.size(), seen[s].aiming, seen[s].turn], [told.cards, told.plays.size(), told.aiming, told.turn])
					eq(seen[s].clicks, told.clicks)


func test_the_screen_says_no_before_the_host_does() -> void:
	var seen := Seen.new(0)
	seen.hear({"type": "hand", "number": 1, "starter": 1, "rank": K, "cards": {0: 2, 1: 2, 2: 1}, "clicks": {0: 0, 1: 0, 2: 0}}, 1, [C, A])
	eq([seen.refusal([0]), seen.refusal([0, 1]), seen.refusal([])], ["", Hand.ON_ITS_OWN, Hand.HOW_MANY])
	eq(seen.others(), [1, 2])
	ok(not seen.must_call())
	seen.hear({"type": "play", "player": 1, "count": 2, "which": [0, 1], "left": 0}, 2)
	seen.hear({"type": "play", "player": 2, "count": 1, "which": [0], "left": 0}, 0)
	ok(seen.my_turn() and seen.must_call())
	eq(seen.refusal([0]), Hand.MUST_CALL)


func test_the_bot_isnt_a_fool() -> void:
	var r := dealt([[K, A, A], [K, K, K, J, A], [A, A]])
	r.play(0, cards([0]))
	for seed in 20:
		var move: Dictionary = Bot.new("careful", rng_of(seed)).move(r.told(1))
		ok(move.move == "play" and not 4 in move.cards, "nothing to lie about yet")
	r = dealt([[K, A, A, A, Q], [A, Q, A, A, Q], [A, Q, A, A, A]])
	for s in 3:
		r.play(s, cards([0, 1, 2]))
	r.play(0, cards([0, 1]))
	eq(Bot.new("careful", rng_of(1)).move(r.told(1)), LIAR, "eleven kings, and none of them here")
