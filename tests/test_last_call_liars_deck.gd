extends "res://tests/test_case.gd"
## Last Call in Liar's Deck.

const Adapter = preload("res://mod/mutations/last_call/liars_deck/adapter.gd")
const Bot = preload("res://mod/modes/liars_deck/rules/bot.gd")
const Cards = preload("res://mod/modes/liars_deck/rules/cards.gd")
const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const Hand = preload("res://mod/modes/liars_deck/rules/hand.gd")
const HouseRules = preload("res://tests/house_rules.gd")
const Pot = preload("res://mod/mutations/last_call/liars_deck/pot.gd")
const Referee = preload("res://mod/mutations/last_call/liars_deck/referee.gd")
const Round = preload("res://mod/modes/liars_deck/rules/round.gd")
const Rules = preload("res://mod/mutations/last_call/liars_deck/rulebook.gd")
const RulesPage = preload("res://mod/mutations/last_call/rules_page.gd")

const K := Cards.KING
const Q := Cards.QUEEN
const J := Cards.JOKER
const ABOUT_CARDS := ["bald_faced_lie", "lie_detector", "bar_fight"]
## Whoever's out gets toasted, too.
const ON := {"last_rites": {"enabled": true}}
const NOTHING: Array[Dictionary] = []


class FakeMutation:
	extends RefCounted
	var heard := []
	var config := HouseRules.of(Rules.new(), "usual", ON)
	func rules() -> Dictionary: return config
	func judge(event: Dictionary, delay: float) -> void: heard.append([event.type, delay])


class FakeSession:
	extends RefCounted
	var args := {}
	var added := []
	func add_child(n: Node) -> void: added.append(n)


func ref(which := "usual", overrides := {}, dials := {}, final_round := false) -> Referee:
	var r := Referee.new(HouseRules.of(Rules.new(), which, ON if overrides.is_empty() else overrides), dials)
	r.set_players([0, 1, 2, 3])
	load_up(r, 0, final_round)
	return r


## Only this rule.
func only(rule: String, dials := {}) -> Referee:
	var off := {}
	for id in Rules.ORDER:
		off[id] = {"enabled": id == rule}
	return ref("usual", off, dials)


func load_up(r: Referee, round_index := 0, final_round := false) -> Array:
	return r.handle({"type": "load", "lives": 1, "blanks": 0, "round_index": round_index, "final_round": final_round})


## A new hand, about kings, and these play a card each.
func open(r: Referee, who: Array) -> void:
	eq(r.handle({"type": "hand", "number": 1, "starter": who[0], "rank": K, "cards": {0: 5, 1: 5, 2: 5, 3: 5}, "clicks": {}}), NOTHING)
	for s in who:
		eq(r.handle(played(s)), NOTHING, "nothing until the cards are turned over")


func played(who: int) -> Dictionary:
	return {"type": "play", "player": who, "count": 1, "which": [0], "left": 4}


## `player`'s last cards are turned over. After Chaos these are who's in.
func called(player: int, caller: int, cards: Array, alive := [0, 1, 2, 3]) -> Dictionary:
	var verdict := Hand.verdict(cards, K)
	var shooters: Array = {Hand.TRUE: [caller], Hand.LIE: [player], Hand.MASTER: [player], Hand.CHAOS: alive}[verdict]
	return {"type": "call", "caller": caller, "player": player, "count": cards.size(), "rank": K, "cards": cards,
		"verdict": verdict, "shooters": shooters, "aiming": verdict in [Hand.CHAOS, Hand.MASTER]}


## `who`: [[shooter, target, live, one_in]], all with one charge.
func shots(r: Referee, who: Array) -> Array:
	var all := who.map(func(w): return {"shooter": w[0], "target": w[1], "live": w[2], "one_in": w[3] if w.size() > 3 else 6})
	var calls := r.handle({"type": "shots", "shots": all})
	var dead := []
	for w in who:
		if w[2]:
			dead.append(w[1])
		calls.append_array(r.handle(shot(w[0], w[1], w[2], 0 if w[1] in dead else 1)))
	return calls


func shot(shooter: int, target: int, live: bool, health_after: int) -> Dictionary:
	return {"type": "shot", "shooter": shooter, "target": target, "shell": "live" if live else "blank", "sawed": false, "damage": 1, "target_health_after": health_after}


func won(r: Referee, winner: int) -> Array:
	return r.handle({"type": "round_won", "winner": winner, "health": int(winner >= 0), "max_health": 1})


# --- The pot ------------------------------------------------------------------------------------------

func test_whoever_pulls_drinks_the_pot() -> void:
	var r := only("the_pot")
	open(r, [0, 1, 2, 3, 0, 1, 2])
	var calls := r.handle(called(2, 3, [Q]))
	eq(drinks_of(calls[0]), {2: "sip:3"}, "everyone's first is free")
	ok("3 PLAYS LATER" in calls[0].detail, calls[0].detail)
	eq(shots(r, [[2, 2, false]]), [], "once")
	open(r, [2, 3, 0, 1, 2])
	calls = r.handle(called(2, 3, [K]))
	eq(drinks_of(calls[0]), {3: "sip:1"}, "it starts over, and a wrong caller drinks it too")
	ok("1 PLAY LATER" in calls[0].detail, calls[0].detail)
	open(r, [2, 3])
	eq(r.handle(called(3, 0, [Q])), NOTHING, "nothing in it")


func test_the_pot_after_a_master() -> void:
	var r := only("the_pot")
	open(r, [0, 1, 0, 1, 0])
	eq(r.handle(called(0, 1, [Cards.MASTER])), NOTHING, "nobody knows yet who it's for")
	eq(drinks_of(shots(r, [[0, 3, false]])[0]), {3: "sip:3"}, "whoever's shot at, hit or not")
	open(r, [0, 1, 0])
	r.handle(called(0, 1, [Cards.MASTER]))
	r.handle({"type": "left", "player": 2, "called_off": true})
	open(r, [0, 1, 0])
	eq(drinks_of(r.handle(called(0, 1, [Q]))[0]), {0: "sip:2"}, "they left before it was drunk: it's still there")


func test_the_pot_after_chaos() -> void:
	var r := only("the_pot")
	open(r, [0, 1, 3, 0, 1])
	eq(drinks_of(r.handle(called(1, 3, [Cards.CHAOS], [3, 0, 1]))[0]), {0: "sip:2", 1: "sip:2", 3: "sip:2"}, "everyone who's in, all of it each")
	eq(shots(r, [[3, 0, false], [0, 1, false], [1, 0, false]]), [])


func test_the_pot_stays_if_the_hand_is_called_off() -> void:
	var r := only("the_pot")
	open(r, [0, 1, 0, 1])
	r.handle({"type": "left", "player": 3, "called_off": true})
	open(r, [0, 1, 0])
	eq(drinks_of(r.handle(called(0, 1, [Q]))[0]), {0: "sip:3"}, "two from before, and a free one each again")
	open(r, [0, 1, 0])
	load_up(r, 1)
	open(r, [0, 1])
	eq(r.handle(called(1, 0, [Q])), NOTHING, "but not for the next round")


func test_everyones_pot_is_the_referees() -> void:
	var r := ref("everything", {}, {}, true)
	var mine := Pot.new()
	mine.hear({"type": "load", "round_index": 0, "final_round": true}, r.config)
	mine.hear({"type": "hand"}, r.config)
	for s in [0, 1, 0, 1]:
		mine.hear(played(s), r.config)
	var due: int = mine.count(r.config.the_pot)
	eq(due, 8, "two plays, two sips each, in the last round")
	open(r, [0, 1, 0, 1])
	eq(drinks_of(find(r.handle(called(1, 0, [Q])), "the_pot")), {1: "sip:%d" % due}, "what the screen said")
	mine.hear(called(1, 0, [Q]), r.config)
	eq(mine.count(r.config.the_pot), 0)


# --- The cards --------------------------------------------------------------------------------------------

func test_not_one_of_them_real() -> void:
	var r := only("bald_faced_lie")
	var c := find(r.handle(called(1, 2, [Q, Q])), "bald_faced_lie")
	eq(drinks_of(c), {1: "sip:4"})
	ok("TWO KINGS" in c.detail, c.detail)
	for t in [[[Q], "one card is just a lie"], [[Q, K, Q], "one's real"], [[Q, J], "a joker is as good"], [[K, K], "true"], [[Cards.CHAOS], "no lie"]]:
		eq(r.handle(called(1, 2, t[0])), NOTHING, t[1])


func test_the_second_liar_you_catch() -> void:
	var r := only("lie_detector")
	eq(r.handle(called(0, 1, [Q])), NOTHING, "the first")
	eq(r.handle(called(0, 2, [Q])), NOTHING, "someone else's first")
	for cards in [[K], [Cards.CHAOS], [Cards.MASTER]]:
		eq(r.handle(called(0, 1, cards)), NOTHING, "that was no liar")
	var c := find(r.handle(called(3, 1, [Q, K])), "lie_detector")
	eq([c.subject, c.handout], [1, {"kind": "sip", "count": 3}])
	eq(r.handle(called(3, 1, [Q])), NOTHING, "count again")
	load_up(r, 1)
	eq(r.handle(called(3, 1, [Q])), NOTHING, "from nothing in a new round")


func test_a_detector_that_had_to_wait() -> void:
	var r := ref()
	r.handle(called(0, 1, [Q]))
	eq(rules_of(r.handle(called(2, 1, [Q, Q]))), ["bald_faced_lie"], "one call a hand")
	var c := find(r.handle(called(0, 1, [Q])), "lie_detector")
	ok("3 LIARS" in c.detail, "it isn't lost: %s" % c.detail)


func test_chaos_is_for_everyone() -> void:
	var c := find(only("bar_fight").handle(called(1, 2, [Cards.CHAOS], [2, 1])), "bar_fight")
	eq(drinks_of(c), {0: "sip:2", 1: "sip:2", 2: "sip:2", 3: "sip:2"}, "those who are out as well")


# --- The guns -----------------------------------------------------------------------------------------------

func test_a_click_at_bad_odds() -> void:
	var r := only("not_today")
	var c := find(pull(r, 3), "not_today")
	eq([c.subject, c.handout], [1, {"kind": "sip", "count": 3}])
	ok("ONE IN 3" in c.detail, c.detail)
	eq(rules_of(pull(r, 2)), ["not_today"])
	eq(pull(r, 4), [], "that was nothing")
	eq(pull(r, 2, true), [], "that was it")
	for t in [[0.5, [2]], [0.33, [2, 3]], [0.25, [2, 3, 4]], [0.2, [2, 3, 4, 5]]]:
		r = only("not_today", {"not_today_threshold": t[0]})
		eq(range(2, 7).filter(func(n): return not pull(r, n).is_empty()), t[1], "the dial at %s" % t[0])


func pull(r: Referee, one_in: int, live := false) -> Array:
	r.handle(called(1, 2, [Q]))
	return shots(r, [[1, 1, live, one_in]])


func test_someone_elses_trigger_is_no_risk_of_yours() -> void:
	var r := only("not_today")
	r.handle(called(1, 2, [Cards.MASTER]))
	eq(shots(r, [[1, 0, false, 2]]), [])
	r.handle(called(1, 0, [Cards.CHAOS], [0, 1]))
	eq(shots(r, [[0, 1, false, 2], [1, 0, false, 2]]), [])


func test_a_master_that_only_clicks() -> void:
	var r := only("empty_threat")
	r.handle(called(1, 2, [Cards.MASTER]))
	eq(drinks_of(find(shots(r, [[1, 3, false]]), "empty_threat")), {1: "sip:3"}, "whoever fired")
	r.handle(called(1, 2, [Cards.MASTER]))
	eq(shots(r, [[1, 3, true]]), [], "no threat, that one")
	r.handle(called(1, 2, [Q]))
	eq(shots(r, [[1, 1, false]]), [], "no master")


func test_two_guns_on_you() -> void:
	var r := only("most_wanted")
	r.handle(called(1, 0, [Cards.CHAOS]))
	var calls := shots(r, [[0, 1, false], [1, 0, true], [2, 1, false], [3, 1, false]])
	eq([rules_of(calls), calls[0].subject, calls[0].handout], [["most_wanted"], 1, {"kind": "sip", "count": 3}], "one gun was enough for 0")
	ok("3 GUNS" in calls[0].detail, calls[0].detail)
	r.handle(called(1, 0, [Cards.CHAOS]))
	eq(shots(r, [[0, 1, false], [1, 0, false], [2, 1, true], [3, 0, false]]).map(func(c): return c.subject), [0], "one of them has to live")
	r.handle(called(1, 0, [Cards.CHAOS]))
	eq(shots(r, [[0, 1, false], [1, 0, false], [2, 1, false], [3, 0, false]]).map(func(c): return c.subject), [0, 1], "two against two")


func test_nothing_gives_a_shot_away() -> void:
	var r := ref("everything")
	open(r, [0, 1, 0, 1])
	r.handle(called(1, 0, [Cards.CHAOS]))
	eq(r.handle({"type": "shots", "shots": [[0, 1, true], [1, 0, false], [2, 1, false], [3, 1, false]].map(func(w):
		return {"shooter": w[0], "target": w[1], "live": w[2], "one_in": 6})}), NOTHING, "the guns haven't gone off")
	eq(r.handle(shot(0, 1, true, 0)), NOTHING, "nor have the others")
	eq(r.handle(shot(1, 0, false, 1)), NOTHING)
	eq(r.handle(shot(2, 1, false, 0)), NOTHING)
	eq(rules_of(r.handle(shot(3, 1, false, 0))), ["first_blood", "flatline", "last_rites"], "now they all have")


# --- Dying -------------------------------------------------------------------------------------------------

func test_dying() -> void:
	var r := ref()
	r.handle(called(1, 2, [Q]))
	var calls := shots(r, [[1, 1, true]])
	eq(rules_of(calls), ["flatline", "last_rites"])
	eq([drinks_of(calls[0]), drinks_of(calls[1])], [{1: "shot:1"}, {0: "sip:1", 2: "sip:1", 3: "sip:1"}], "a shot, and a toast")
	eq(won(r, 0), NOTHING, "every winner's on their last charge, without a scratch: nothing to say about it")


func test_dying_together() -> void:
	var r := ref("usual", {"first_blood": {"enabled": true}, "last_rites": {"enabled": true}})
	r.handle(called(1, 0, [Cards.CHAOS]))
	var calls := shots(r, [[0, 1, true], [1, 2, true], [2, 1, true], [3, 0, false]])
	eq(rules_of(calls), ["first_blood", "flatline", "last_rites"], "a card each, not one for every body")
	eq(drinks_of(calls[0]), {1: "sip:1", 2: "sip:1"}, "neither was first")
	eq([calls[1].drinks.size(), drinks_of(calls[1])], [2, {1: "shot:1", 2: "shot:1"}], "two bullets, one death")
	eq(drinks_of(calls[2]), {0: "sip:1", 1: "sip:1", 2: "sip:1", 3: "sip:1"}, "they drink to each other")
	ok("2 " in calls[1].detail and "2 " in calls[2].detail, "%s %s" % [calls[1].detail, calls[2].detail])
	r.handle(called(0, 3, [Q]))
	eq(rules_of(shots(r, [[0, 0, true]])), ["flatline", "last_rites"], "first blood's been had")


func test_nobody_left() -> void:
	var r := ref("everything", {"flatline": {"kind": "shot"}})
	r.handle(called(1, 0, [Cards.CHAOS], [0, 1, 3]))
	var calls := shots(r, [[0, 1, true], [1, 3, true], [3, 0, true]])
	eq(rules_of(calls), ["flatline"], "one card says it all")
	eq(drinks_of(calls[0]), {0: "shot:1", 1: "shot:1", 2: "shot:1", 3: "shot:1"}, "2 was out already, and drinks as well")
	eq(won(r, -1), NOTHING)
	r = ref()
	r.handle(called(1, 0, [Cards.CHAOS], [0, 1]))
	eq(drinks_of(shots(r, [[0, 1, true], [1, 0, false]])[0]), {1: "shot:1"}, "someone's left")


func test_more_charges() -> void:
	var r := ref("usual", {"first_blood": {"enabled": true}, "last_rites": {"enabled": true}})
	r.handle(called(1, 0, [Cards.CHAOS]))
	r.handle({"type": "shots", "shots": [[0, 1], [1, 0], [2, 1], [3, 2]].map(func(w): return {"shooter": w[0], "target": w[1], "live": w[1] == 1, "one_in": 6})})
	var calls := []
	for w in [[0, 1, true], [1, 0, false], [2, 1, true], [3, 2, false]]:
		calls.append_array(r.handle(shot(w[0], w[1], w[2], 1 if w[1] == 1 else 2)))
	eq(rules_of(calls), ["first_blood", "most_wanted"], "hit, and still here")
	eq(drinks_of(calls[0]), {1: "sip:1"})


## The guns are going off when they leave, so theirs may never come.
func test_someone_leaves_before_their_shot() -> void:
	var r := ref()
	for how in ["hand", "round_won"]:
		r.handle(called(1, 0, [Cards.CHAOS], [0, 1, 2]))
		r.handle({"type": "shots", "shots": [[0, 1], [1, 0], [2, 1]].map(func(w): return {"shooter": w[0], "target": w[1], "live": w[0] == 0, "one_in": 6})})
		eq(r.handle(shot(0, 1, true, 0)), NOTHING)
		r.handle({"type": "left", "player": 2, "called_off": false})
		eq(rules_of(r.handle({"type": how})), ["flatline", "last_rites"], "1 is still out: %s" % how)
		eq(r.handle({"type": "round_won"}), NOTHING, "once")


## Any order, any mix: a whole lot of real rounds.
func test_real_rounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in 60:
		var r := ref("everything")
		var players := 2 + i % 3
		r.set_players(range(players))
		var round := Round.new(range(players), 1, rng, i % players)
		var bots := range(players).map(func(_s): return Bot.new("reckless", rng))
		var flatlines := {}
		var firsts := 0
		while not round.is_over():
			r.handle(round.deal().events[0])
			while round.is_on():
				var s: int = round.turn if round.aiming.is_empty() else round.aiming[0]
				var events: Array = round.play(s, bots[s].move(round.told(s))).events
				if events[-1].type == "call" and not events[-1].aiming:
					events += round.pull(events[-1].shooters[0]).events
				for e in events:
					var rules := rules_of(r.handle(e))
					ok(e.type in ["call", "shots"] or rules.is_empty(), "%s: %s" % [e.type, rules])
					ok(rules.all(func(id): return id == "the_pot" or id in ABOUT_CARDS) and rules.size() <= 2, str(rules))
					for id in rules:
						seen[id] = true
					if e.type != "shots":
						continue
					var calls := []
					for pulled in e.shots:
						calls.append_array(r.handle(shot(pulled.shooter, pulled.target, pulled.live, round.health[pulled.target])))
					ok(rules_of(calls).all(func(id): return id == "most_wanted" or rules_of(calls).count(id) == 1), "no card twice: %s" % [rules_of(calls)])
					firsts += rules_of(calls).count("first_blood")
					for d in find(calls, "flatline").get("drinks", []):
						ok(not flatlines.has(d.socket) or round.in_play().is_empty(), "nobody dies twice")
						flatlines[d.socket] = true
					for id in rules_of(calls):
						seen[id] = true
		eq(flatlines.size(), players - round.in_play().size(), "a drink for everyone who died")
		ok(firsts == 1 or round.in_play().is_empty(), "first blood: %d" % firsts)
	eq(Rules.ORDER.filter(func(id): return not seen.has(id)), ["last_orders", "closing_time"], "they all come up, but for what's about the last round")


# --- The rules ------------------------------------------------------------------------------------------------

func test_closing_time() -> void:
	var r := ref("usual", {"closing_time": {"enabled": true, "count": 2}})
	eq(rules_of(load_up(r, 1, true)), ["closing_time"], "announced")
	eq(load_up(r, 1, true), [], "once, not every hand")
	open(r, [0, 1, 0])
	var calls := r.handle(called(0, 1, [Q, Q]))
	eq([drinks_of(calls[0]), drinks_of(calls[1])], [{0: "sip:2"}, {0: "sip:8"}])


func test_the_presets_go_up() -> void:
	var book := Rules.new()
	var sips := func(c: Dictionary) -> int:
		if not c.enabled:
			return 0
		return int(c.count) if c.kind == Drinks.SIP else 12
	var totals := [0, 0, 0]
	for id in Rules.ORDER:
		var costs := ["casual", "standard", "degenerate"].map(func(p): return sips.call(book.preset(p)[id]))
		ok(costs[0] <= costs[1] and costs[1] <= costs[2], "%s: %s" % [id, costs])
		for i in 3:
			totals[i] += costs[i]
		ok(id == "closing_time" or book.preset("sober")[id].kind == Drinks.WATER, "sober %s" % id)
	ok(totals[0] < totals[1] and totals[1] < totals[2], str(totals))


func test_no_rule_for_what_always_or_never_happens() -> void:
	for id in ["took_a_live", "clean_sweep", "by_a_thread"]: # one charge each
		ok(not Rules.new().standard().has(id) and not id in Rules.ORDER, id)
	eq(Rules.new().items(), [])
	for id in Rules.ORDER:
		for word in ["item", "briefcase", "shell", "blank"]:
			ok(not word in Rules.new().info(id).desc.to_lower(), "%s: %s" % [id, Rules.new().info(id).desc])


func test_how_the_menu_puts_it() -> void:
	var page := RulesPage.new()
	page._book = Rules.new()
	page._config = HouseRules.of(page._book, "usual", {"the_pot": {"every": 3}})
	page._menu = {"mutations": []}
	for t in [["the_pot", "Every third play puts one in: 1 SIP."], ["bar_fight", "Everyone drinks: 2 SIPS."], ["not_today", "You hand out: 3 SIPS."]]:
		ok(page._describe(t[0]).ends_with(t[1]), page._describe(t[0]))


# --- At the table ------------------------------------------------------------------------------------------------

func test_the_adapter() -> void:
	var a := Adapter.new()
	var mutation := FakeMutation.new()
	a.session = FakeSession.new()
	a.mutation = mutation
	a.enter()
	var amount := func() -> String: return a._view._words.text if a._view._count > 0 else "EMPTY" if a._view._count == 0 else ""
	a.on_load({"type": "load", "lives": 1, "blanks": 0, "round_index": 0, "final_round": false})
	a.on_hand({"type": "hand", "number": 1, "starter": 0, "rank": K, "cards": {0: 5, 1: 5}, "clicks": {}})
	eq(amount.call(), "EMPTY")
	for s in [0, 1, 0, 1, 0]:
		a.on_play(played(s))
	eq(amount.call(), "3 SIPS")
	a.on_call(called(0, 1, [Cards.MASTER]))
	eq(amount.call(), "3 SIPS", "nobody has drunk it yet")
	a.on_shots({"type": "shots", "shots": [{"shooter": 0, "target": 1, "live": true, "one_in": 6}]})
	eq(amount.call(), "EMPTY", "drunk")
	a.on_shot(shot(0, 1, true, 0))
	a.on_left({"type": "left", "player": 1, "called_off": false})
	a.on_round_won({"type": "round_won", "winner": 0, "health": 1, "max_health": 1})
	eq(amount.call(), "", "gone between rounds")
	eq(mutation.heard.map(func(h): return h[0]), ["load", "hand", "play", "play", "play", "play", "play", "call", "shots", "shot", "left", "round_won"], "the referee hears it all")
	eq([a.note(), a.report(), a.share_items()], ["", {}, {}], "not a word about items")
	eq(a.banner().size(), 1)
	mutation.config.the_pot.enabled = false
	a.on_load({"type": "load", "lives": 1, "blanks": 0, "round_index": 1, "final_round": false})
	eq([a.banner(), amount.call()], [[], ""], "no pot, no pot on screen")
	a._view.free()
