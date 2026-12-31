extends "res://tests/test_case.gd"
## Last Call in Liar's Dice.

const Adapter = preload("res://mod/mutations/last_call/liars_dice/adapter.gd")
const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")
const Bot = preload("res://mod/modes/liars_dice/rules/bot.gd")
const HouseRules = preload("res://tests/house_rules.gd")
const Items = preload("res://mod/modes/liars_dice/items/catalog.gd")
const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Bar = preload("res://mod/mutations/last_call/bar/items.gd")
const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const Options = preload("res://mod/mutations/last_call/options.gd")
const Pot = preload("res://mod/mutations/last_call/liars_dice/pot.gd")
const Referee = preload("res://mod/mutations/last_call/liars_dice/referee.gd")
const Round = preload("res://mod/modes/liars_dice/rules/round.gd")
const Rules = preload("res://mod/mutations/last_call/liars_dice/rulebook.gd")
const RulesMenu = preload("res://mod/ui/rules_menu.gd")
const RulesPage = preload("res://mod/mutations/last_call/rules_page.gd")

const BLUFFS := ["bullseye", "bald_faced_lie", "lie_detector", "long_shot", "dead_on", "poker_face"]
## Five fives, one of them a one.
const CUPS := {0: [5, 5, 5, 3, 4], 1: [1, 3, 3, 4, 6], 2: [6, 6, 4, 4, 3], 3: [5, 6, 6, 3, 3]}


class FakeMutation:
	extends RefCounted
	var heard := []
	var config := HouseRules.of(Rules.new())
	func rules() -> Dictionary: return config
	func judge(event: Dictionary, delay: float) -> void: heard.append([event.type, delay])


class FakeSession:
	extends RefCounted
	var args := {}
	var added := []
	func add_child(n: Node) -> void: added.append(n)


func ref(which := "usual", overrides := {}, dials := {}, final_round := false) -> Referee:
	var r := Referee.new(HouseRules.of(Rules.new(), which, overrides), dials)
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


## A hand: `bids` are [player, count, face], and the caller calls the last one. These are the cups.
func play(r: Referee, bids: Array, caller: int, cups := CUPS) -> Array:
	open(r, bids)
	return r.handle(called(bids[-1], caller, cups))


func open(r: Referee, bids: Array) -> void:
	r.handle({"type": "hand", "number": 1, "starter": bids[0][0], "dice": {}})
	var over := {}
	for b in bids:
		eq(r.handle({"type": "bid", "player": b[0], "count": b[1], "face": b[2], "over": over}), [] as Array[Dictionary], "nothing until the dice are shown")
		over = {"count": b[1], "face": b[2]}


func called(bid: Array, caller: int, cups := CUPS) -> Dictionary:
	var found := 0
	for s in cups:
		found += cups[s].count(bid[2]) + (cups[s].count(1) if bid[2] != 1 else 0)
	var right: bool = found < bid[1]
	return {"type": "call", "caller": caller, "call": "liar", "bidder": bid[0], "count": bid[1], "face": bid[2],
		"cups": cups, "found": found, "right": right, "losers": [bid[0] if right else caller]}


func spot_on(bid: Array, caller: int, cups := CUPS) -> Dictionary:
	var e := called(bid, caller, cups)
	var right: bool = e.found == bid[1]
	var losers := range(4).filter(func(s): return s != caller) if right else [caller]
	e.merge({"call": "spot_on", "right": right, "losers": losers}, true)
	return e


func shot(r: Referee, who: int, left: int) -> Array:
	return r.handle({"type": "shot", "shooter": who, "target": who, "shell": "live", "sawed": false, "damage": 1, "target_health_after": left})


# --- The pot ------------------------------------------------------------------------------------------

func test_the_loser_drinks_the_pot() -> void:
	var r := only("the_pot")
	var calls := play(r, [[0, 2, 5], [1, 3, 5], [2, 4, 5], [3, 6, 5]], 0)
	eq(drinks_of(calls[0]), {3: "sip:3"}, "a sip a raise; opening is free")
	ok("3 RAISES" in calls[0].detail, calls[0].detail)
	calls = play(r, [[0, 2, 5], [1, 4, 5]], 2)
	eq(drinks_of(calls[0]), {2: "sip:1"}, "it starts over, and a wrong caller drinks it too")
	ok("1 RAISE," in calls[0].detail, calls[0].detail)
	eq(play(r, [[0, 9, 5]], 1), [], "nothing in it")


func test_the_pot_stays_if_the_hand_is_called_off() -> void:
	var r := only("the_pot")
	open(r, [[0, 2, 5], [1, 3, 5], [2, 4, 5]])
	r.handle({"type": "left", "player": 3, "called_off": true})
	eq(drinks_of(play(r, [[0, 2, 5], [1, 9, 5]], 2)[0]), {1: "sip:3"}, "two from before")
	open(r, [[0, 2, 5], [1, 3, 5]])
	load_up(r, 1)
	eq(play(r, [[0, 9, 5]], 1), [], "but not for the next round")


func test_everyones_pot_is_the_referees() -> void:
	var r := ref("everything", {}, {}, true)
	var mine := Pot.new()
	mine.hear({"type": "load", "round_index": 0, "final_round": true}, r.config)
	for over in [{}, {"count": 2, "face": 5}, {"count": 3, "face": 5}]:
		mine.hear({"type": "bid", "over": over}, r.config)
	var due: int = mine.count(r.config.the_pot)
	eq(due, 8, "two raises, two sips each, in the last round")
	eq(drinks_of(find(play(r, [[0, 2, 5], [1, 3, 5], [2, 9, 5]], 3), "the_pot")), {2: "sip:%d" % due}, "what the screen said")
	mine.hear({"type": "call"}, r.config)
	eq(mine.count(r.config.the_pot), 0)


# --- Bluffing -------------------------------------------------------------------------------------------

func test_caught_with_nothing() -> void:
	var r := only("bald_faced_lie")
	var c := find(play(r, [[0, 2, 5], [2, 6, 5]], 3), "bald_faced_lie")
	eq(drinks_of(c), {2: "sip:4"}, "not a five, not a one")
	ok("6 FIVES" in c.detail, c.detail)
	eq(play(r, [[1, 6, 5]], 2), [], "a one is as good as a five")
	eq(play(r, [[1, 3, 1]], 2), [], "a one is a one")
	eq(drinks_of(play(r, [[2, 3, 1]], 3)[0]), {2: "sip:4"})
	eq(play(r, [[2, 5, 5]], 3), [], "it was true: nobody's caught")


func test_the_second_liar_you_catch() -> void:
	var r := only("lie_detector")
	eq(play(r, [[0, 9, 5]], 1), [], "the first")
	eq(play(r, [[0, 9, 5]], 2), [], "someone else's first")
	eq(play(r, [[0, 5, 5]], 1), [], "that was no liar")
	var c := find(play(r, [[3, 9, 5]], 1), "lie_detector")
	eq([c.subject, c.handout], [1, {"kind": "sip", "count": 3}])
	eq(play(r, [[3, 9, 5]], 1), [], "count again")
	load_up(r, 1)
	eq(play(r, [[3, 9, 5]], 1), [], "from nothing in a new round")


func test_a_detector_that_had_to_wait() -> void:
	var r := ref()
	play(r, [[0, 9, 5]], 1)
	eq(rules_of(play(r, [[2, 9, 5]], 1)), ["bald_faced_lie"], "one call a hand")
	var c := find(play(r, [[0, 9, 5]], 1), "lie_detector")
	ok("3 LIARS" in c.detail, "it isn't lost: %s" % c.detail)


func test_a_long_shot_that_was_true() -> void:
	var cups := {0: [5, 5, 5, 5, 5], 1: [1, 1, 5, 2, 2], 2: [5, 2, 2, 3, 3], 3: [2, 2, 3, 3, 4]}
	var r := only("long_shot")
	var c := find(play(r, [[0, 9, 5]], 1, cups), "long_shot")
	eq(drinks_of(c), {1: "sip:2", 2: "sip:2", 3: "sip:2"}, "everyone else")
	ok("9 FIVES WAS A 19% BID" in c.detail, c.detail)
	eq(play(r, [[0, 8, 5]], 1, cups), [], "34%")
	eq(play(r, [[0, 10, 5]], 1, cups), [], "it wasn't true")
	ok("long_shot" in rules_of(play(only("long_shot", {"long_shot_threshold": 0.35}), [[0, 8, 5]], 1, cups)), "the dial")
	ok(not "long_shot" in rules_of(play(only("long_shot", {"long_shot_threshold": 0.15}), [[0, 9, 5]], 1, cups)), "either way")
	eq(rules_of(play(ref(), [[0, 9, 5]], 1, cups)), ["long_shot"], "exactly right as well, but one call a hand")


func test_exactly_right() -> void:
	var r := only("dead_on")
	var c := find(play(r, [[0, 5, 5]], 1), "dead_on")
	eq([c.subject, c.handout], [0, {"kind": "sip", "count": 3}], "whoever bid it")
	ok("5 FIVES, AND NOT ONE MORE" in c.detail and "HANDS OUT 3 SIPS" in c.detail, c.detail)
	eq(play(r, [[0, 4, 5]], 1), [], "one to spare")
	eq(play(r, [[0, 6, 5]], 1), [], "one short")


func test_calling_it_spot_on() -> void:
	var r := ref()
	open(r, [[0, 2, 5], [1, 4, 5], [2, 5, 5]])
	var calls := r.handle(spot_on([2, 5, 5], 3))
	eq(rules_of(calls), ["the_pot", "bullseye"], "not who bid it: they lose this one")
	eq(drinks_of(calls[0]), {0: "sip:2", 1: "sip:2", 2: "sip:2"}, "everyone else lost the hand: they all drink the pot")
	ok("EVERYONE ELSE" in calls[0].detail and calls[0].subject == 3, calls[0].detail)
	eq([calls[1].subject, calls[1].handout], [3, {"kind": "sip", "count": 4}])
	ok("EXACTLY 5 FIVES" in calls[1].detail, calls[1].detail)
	for bid in [[2, 9, 5], [2, 4, 5]]: # a lie from someone with nothing, and more than enough
		open(r, [[0, 2, 5], bid])
		calls = r.handle(spot_on(bid, 3))
		eq([rules_of(calls), drinks_of(calls[0])], [["the_pot"], {3: "sip:1"}], "wrong: the pot's enough")


func test_getting_away_with_it() -> void:
	var r := only("poker_face")
	var c := find(play(r, [[2, 3, 5], [3, 4, 5], [0, 9, 5]], 1), "poker_face")
	eq([c.subject, c.handout], [2, {"kind": "sip", "count": 3}])
	ok("3 FIVES" in c.detail, c.detail)
	eq(play(r, [[3, 4, 5], [0, 9, 5]], 1), [], "no bluff in this hand: the last one's bids are gone")
	eq(play(r, [[0, 2, 5], [2, 9, 5]], 1), [], "not if it's called")
	eq(play(r, [[2, 3, 5], [0, 4, 5], [2, 9, 5]], 3), [], "or if you lose the hand after all")
	eq(play(r, [[2, 3, 5], [0, 5, 5]], 2), [], "in any way")
	c = find(play(r, [[0, 1, 2], [2, 3, 5], [3, 9, 5]], 0), "poker_face")
	eq(c.subject, 2, "the last one who did")


func used(by: int, item: int, target := -1) -> Dictionary:
	return {"type": "dice_item", "player": by, "item": item, "target": by if target < 0 else target, "dice": {}}


## Nobody knows any more what they had when they bid it: it may have been true.
func test_dice_that_have_changed_since() -> void:
	for item in [Items.PLIERS, Items.RABBITS_FOOT]:
		var by := 3 if item == Items.PLIERS else 2
		var r := only("bald_faced_lie")
		open(r, [[0, 2, 5], [2, 6, 5]])
		eq(r.handle(used(by, item, 2)), [], "an item by itself isn't called")
		eq(r.handle(called([2, 6, 5], 3)), [], "%s: they may have had one" % item)
		r = only("poker_face")
		open(r, [[2, 3, 5], [3, 4, 5]])
		r.handle(used(by, item, 2))
		eq(r.handle(called([3, 4, 5], 0)), [], "%s: nor for getting away with it" % item)
	var r := only("bald_faced_lie")
	open(r, [[0, 2, 5]])
	r.handle(used(2, Items.RABBITS_FOOT))
	r.handle({"type": "bid", "player": 2, "count": 6, "face": 5, "over": {"count": 2, "face": 5}})
	eq(rules_of(r.handle(called([2, 6, 5], 3))), ["bald_faced_lie"], "new dice, and then a lie about those")
	open(r, [[0, 2, 5], [2, 6, 5]])
	r.handle(used(3, Items.PEEPHOLE, 2))
	eq(rules_of(r.handle(called([2, 6, 5], 3))), ["bald_faced_lie"], "looking changes nothing")
	open(r, [[0, 2, 5], [2, 6, 5]])
	r.handle(used(3, Items.PLIERS, 0))
	eq(rules_of(r.handle(called([2, 6, 5], 3))), ["bald_faced_lie"], "someone else's cup")
	eq(rules_of(play(r, [[0, 2, 5], [2, 6, 5]], 3)), ["bald_faced_lie"], "and it's forgotten by the next hand")


func test_one_bluff_a_hand_at_most() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in 12:
		var r := ref("everything")
		var round := Round.new(range(4), 2, {}, rng, i % 4)
		var bots := range(4).map(func(_s): return Bot.new("reckless", rng))
		while not round.is_over():
			r.handle(round.shake().events[0])
			while round.is_on():
				for e in round.play(round.turn, bots[round.turn].move(round.told(round.turn))).events:
					var rules := rules_of(r.handle(e))
					ok(e.type in ["call", "round_won"] or rules.is_empty(), "%s: %s" % [e.type, rules])
					ok(rules.size() <= 2 and rules.filter(func(id): return id in BLUFFS).size() <= 1, str(rules))
					for id in rules:
						seen[id] = true
	ok(seen.size() >= 5, "and they do come up: %s" % [seen.keys()])


# --- Charges and rounds --------------------------------------------------------------------------------------

func test_dying() -> void:
	var r := ref()
	eq(shot(r, 0, 1), [], "the pot was enough")
	var calls := shot(r, 0, 0)
	eq(rules_of(calls), ["flatline"])
	eq(drinks_of(calls[0]), {0: "shot:1"})
	r = ref("everything")
	eq(rules_of(shot(r, 1, 1)), ["first_blood"])
	eq(rules_of(shot(r, 2, 1)), [], "only the first")


func test_winning() -> void:
	var r := ref()
	shot(r, 1, 1)
	eq(drinks_of(r.handle({"type": "round_won", "winner": 0, "health": 2, "max_health": 2})[0]), {1: "sip:2", 2: "sip:2", 3: "sip:2"}, "without a scratch")
	eq(find(r.handle({"type": "round_won", "winner": 1, "health": 1, "max_health": 2}), "by_a_thread").handout, {"kind": "sip", "count": 2})


func test_closing_time() -> void:
	var r := ref("usual", {"closing_time": {"enabled": true, "count": 2}})
	eq(rules_of(load_up(r, 1, true)), ["closing_time"], "announced")
	eq(load_up(r, 1, true), [], "once, not every hand")
	eq(drinks_of(find(play(r, [[0, 2, 5], [2, 9, 5]], 1), "the_pot")), {2: "sip:2"})
	eq(drinks_of(find(play(r, [[2, 9, 5]], 0), "bald_faced_lie")), {2: "sip:8"})


# --- The rules ------------------------------------------------------------------------------------------------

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
	ok(totals[0] < totals[1] and totals[1] < totals[2], str(totals))
	for id in Rules.ORDER:
		ok(id == "closing_time" or book.preset("sober")[id].kind == Drinks.WATER, "sober %s" % id)


func test_how_a_bid_reads() -> void:
	eq([[4, 5], [1, 5], [3, 6], [1, 6], [2, 1]].map(func(b): return Bids.words(b[0], b[1])), ["4 FIVES", "1 FIVE", "3 SIXES", "1 SIX", "2 ONES"])


# --- The bar's items ---------------------------------------------------------------------------------------------

func item(by: int, id: int, more := {}) -> Dictionary:
	var e := {"type": "item", "user": by, "item": id, "chamber": "live", "health": 1, "max_health": 2, "next_socket": -1,
		"next_after": -1, "phone_index": -1, "phone_shell": "", "stolen_from": -1}
	e.merge(more, true)
	return e


func test_the_bars_drinks() -> void:
	var r := ref("usual", {"pickpocket": {"enabled": false}})
	eq(rules_of(r.handle(item(0, Bar.MOONSHINE, {"moonshine_delta": -1, "moonshine_good": false}))), ["moonshine"])
	var c := find(r.handle(item(0, Bar.ROUND_ON_THE_HOUSE)), "round_on_the_house")
	eq(drinks_of(c), {1: "sip:1", 2: "sip:1", 3: "sip:1"})
	eq(rules_of(r.handle({"type": "discard", "user": 0, "item": Bar.MOONSHINE})), ["pour_one_out"])
	eq(r.handle(item(0, 8, {"stolen_from": 2})), [], "robbing someone is free if that's off")
	r.handle(item(1, Bar.LIQUID_COURAGE))
	var shot_at_yourself := {"type": "shot", "shooter": 1, "target": 1, "shell": "live", "sawed": false, "damage": 0, "saved": true, "target_health_after": 2}
	eq(drinks_of(find(r.handle(shot_at_yourself), "liquid_courage")), {1: "sip:4"}, "that's what they pay instead")
	eq(rules_of(r.handle({"type": "round_won", "winner": 1, "health": 2, "max_health": 2})), ["clean_sweep"], "not a scratch")


## Nothing in the briefcase can do these.
func test_no_rule_that_never_comes_up() -> void:
	for id in ["smokers_cough", "self_own", "took_a_live"]:
		ok(not id in Rules.ORDER and not Rules.new().standard().has(id), id)
	var out: Array = Mode.NEEDS.without + Adapter.NEEDS.without
	ok(GameItems.CIGARETTES in out and GameItems.INVERTER in out)
	for id in Rules.ORDER:
		var desc: String = Rules.new().info(id).desc
		for word in ["shell", "blank"]:
			ok(not word in desc.to_lower(), "%s: %s" % [id, desc])


func test_the_menu_shows_items_only_where_there_are_any() -> void:
	for mode in Options.BOOKS:
		var m := RulesMenu.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(m)
		m.mode = mode
		m.shared = {"last_call": {"label": "standard", "rules": Options.book(mode).standard()}}
		RulesPage.new().fill(m)
		var said: Array = m.left.find_children("*", "Label", true, false).map(func(l): return l.text)
		eq("MOONSHINE" in said, not Options.book(mode).items().is_empty(), "%s: %s" % [mode, said])
		m.free()


func test_what_a_pot_says_puts_one_in() -> void:
	for t in [["liars_dice", 4, "Every fourth raise puts one in: 1 SIP."], ["russian_roulette", 1, "Every click puts one in: 1 SIP."]]:
		var page := RulesPage.new()
		page._book = Options.book(t[0])
		page._config = HouseRules.of(page._book, "usual", {"the_pot": {"every": t[1]}})
		page._menu = {"mutations": []}
		ok(page._describe("the_pot").ends_with(t[2]), page._describe("the_pot"))


# --- At the table ------------------------------------------------------------------------------------------------

func test_the_adapter() -> void:
	var a := Adapter.new()
	var mutation := FakeMutation.new()
	a.session = FakeSession.new()
	a.mutation = mutation
	a.enter()
	var amount := func() -> String: return a._view._words.text if a._view._count > 0 else "EMPTY" if a._view._count == 0 else ""
	a.on_load({"type": "load", "lives": 1, "blanks": 0, "round_index": 0, "final_round": false})
	a.on_hand({"type": "hand", "number": 1, "starter": 0, "dice": {0: 5, 1: 5}})
	eq(amount.call(), "EMPTY")
	a.on_bid({"type": "bid", "player": 0, "count": 2, "face": 5, "over": {}})
	a.on_bid({"type": "bid", "player": 1, "count": 3, "face": 5, "over": {"count": 2, "face": 5}})
	a.on_bid({"type": "bid", "player": 0, "count": 6, "face": 5, "over": {"count": 3, "face": 5}})
	eq(amount.call(), "2 SIPS")
	a.on_call(called([0, 6, 5], 1))
	eq(amount.call(), "EMPTY", "drunk")
	a.on_shot({"type": "shot", "shooter": 0, "target": 0, "shell": "live", "target_health_after": 0})
	a.on_left({"type": "left", "player": 0, "called_off": false})
	a.on_round_won({"type": "round_won", "winner": 1, "health": 2, "max_health": 2})
	eq(amount.call(), "", "gone between rounds")
	eq(mutation.heard.map(func(h): return h[0]), ["load", "hand", "bid", "bid", "bid", "call", "shot", "left", "round_won"], "the referee hears it all")
	eq(a.banner().size(), 1)
	mutation.config.the_pot.enabled = false
	a.on_load({"type": "load", "lives": 1, "blanks": 0, "round_index": 1, "final_round": false})
	eq([a.banner(), amount.call()], [[], ""], "no pot, no glass")
	a._view.free()
