extends "res://tests/test_case.gd"
## Last Call in Russian Roulette.

const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const HouseRules = preload("res://tests/house_rules.gd")
const Own = preload("res://mod/modes/russian_roulette/items/catalog.gd")
const Odds = preload("res://mod/modes/russian_roulette/odds.gd")
const Pot = preload("res://mod/mutations/last_call/russian_roulette/pot.gd")
const Referee = preload("res://mod/mutations/last_call/russian_roulette/referee.gd")
const Rules = preload("res://mod/mutations/last_call/russian_roulette/rulebook.gd")


func ref(which := "usual", overrides := {}, dials := {}, final_round := false) -> Referee:
	var r := Referee.new(HouseRules.of(Rules.new(), which, overrides), dials, Odds.new())
	r.set_players([0, 1, 2, 3])
	load_up(r, 0, final_round)
	return r


func load_up(r: Referee, round_index := 0, final_round := false) -> Array:
	return r.handle({"type": "load", "lives": 1, "blanks": 5, "round_index": round_index, "final_round": final_round})


func pull(r: Referee, who: int, shell: String, extra := {}) -> Array:
	var e := {"type": "shot", "shooter": who, "target": who, "shell": shell, "sawed": false, "target_health_after": 1}
	e.merge(extra, true)
	return r.handle(e)


## The next players in turn, all clicks.
func clicks(r: Referee, players: Array) -> void:
	for who in players:
		pull(r, who, "blank")


func item(r: Referee, user: int, id: int, extra := {}) -> Array:
	var e := {"type": "item", "user": user, "item": id, "stolen_from": -1, "chamber": "blank",
		"health": 1, "max_health": 2, "phone_index": -1, "phone_shell": "", "next_socket": -1, "next_after": -1}
	e.merge(extra, true)
	return r.handle(e)


# --- The pot ------------------------------------------------------------------------------------------

func test_the_bang_drinks_the_pot() -> void:
	var r := ref()
	clicks(r, [0, 1, 2])
	var calls := pull(r, 3, "live")
	eq(rules_of(calls), ["the_pot"], "nothing else to say")
	eq(drinks_of(calls[0]), {3: "sip:3"}, "a sip for every click")
	ok("3 CLICKS" in calls[0].detail, calls[0].detail)
	load_up(r)
	pull(r, 0, "blank")
	eq(drinks_of(find(pull(r, 1, "live"), "the_pot")), {1: "sip:1"}, "it starts over")


func test_the_pot_stays_if_nobody_got_shot() -> void:
	var r := ref()
	clicks(r, [0, 1, 2, 3, 0])
	item(r, 1, GameItems.INVERTER, {"chamber": "live"})
	eq(rules_of(pull(r, 1, "blank")), [], "the last one, inverted: no bang, and nothing brave about it")
	load_up(r)
	pull(r, 2, "blank")
	eq(drinks_of(find(pull(r, 3, "live"), "the_pot")), {3: "sip:7"}, "six from the last load and one from this")


func test_the_pot_starts_empty_each_round() -> void:
	var r := ref()
	clicks(r, [0, 1])
	load_up(r, 1)
	pull(r, 2, "blank")
	eq(drinks_of(find(pull(r, 3, "live"), "the_pot")), {3: "sip:1"})


func test_what_the_pot_is_worth() -> void:
	var pot := Pot.new()
	var cfg := HouseRules.of(Rules.new(), "usual", {"closing_time": {"count": 2}})
	cfg.closing_time.enabled = true
	pot.hear({"type": "load", "round_index": 0, "final_round": false}, cfg)
	eq(pot.count(cfg.the_pot), 0, "empty")
	for i in 2:
		pot.hear({"type": "shot", "shell": "blank"}, cfg)
	eq(pot.count(cfg.the_pot), 2)
	eq(pot.count(Rules.rule(true, "shot", 1)), 1, "never a shot per click")
	pot.hear({"type": "load", "round_index": 1, "final_round": true}, cfg)
	pot.hear({"type": "shot", "shell": "blank"}, cfg)
	eq(pot.count(cfg.the_pot), 2, "Closing Time")


func test_a_pot_that_fills_slowly() -> void:
	var r := ref("usual", {"the_pot": {"every": 3}})
	clicks(r, [0, 1])
	eq(rules_of(pull(r, 2, "live")), [], "two clicks aren't a sip yet")
	load_up(r)
	clicks(r, [3, 0, 1, 2])
	var c := find(pull(r, 3, "live"), "the_pot")
	eq(drinks_of(c), {3: "sip:1"}, "four are one")
	ok("4 CLICKS" in c.detail, c.detail)
	load_up(r)
	clicks(r, [0, 1])
	item(r, 2, GameItems.INVERTER)
	eq(find(pull(r, 2, "live"), "the_pot"), {}, "and what was over is gone with it")


func test_everyones_pot_is_the_referees() -> void:
	var r := ref("everything", {}, {}, true)
	var mine := Pot.new()
	mine.hear({"type": "load", "round_index": 0, "final_round": true}, r.config)
	for who in [0, 1, 2]:
		pull(r, who, "blank")
		mine.hear({"type": "shot", "shell": "blank"}, r.config)
	eq(drinks_of(find(pull(r, 3, "live"), "the_pot")), {3: "sip:%d" % mine.count(r.config.the_pot)}, "what the screen said")


# --- Luck and nerve --------------------------------------------------------------------------------------

func test_the_first_pull_hands_out() -> void:
	var c := find(pull(ref(), 0, "live"), "short_straw")
	eq(c.handout, {"kind": "sip", "count": 2})
	var r := ref()
	item(r, 0, GameItems.INVERTER)
	eq(rules_of(pull(r, 0, "live")), ["self_own"], "not bad luck if you did it yourself")


func test_brave_blank_at_the_fifth() -> void:
	var r := ref()
	clicks(r, [0, 1, 2])
	eq(rules_of(pull(r, 3, "blank")), [], "1 in 3")
	var c := find(pull(r, 1, "blank"), "brave_blank")
	eq(drinks_of(c), {0: "sip:2", 2: "sip:2", 3: "sip:2"}, "1 in 2")
	ok("50%" in c.detail, c.detail)
	for t in [[0.33, 4], [0.25, 3], [0.2, 2]]:
		r = ref("usual", {}, {"brave_blank_threshold": t[0]})
		clicks(r, range(t[1] - 2))
		eq(rules_of(pull(r, 2, "blank")), [], "the dial at %.2f: not yet" % t[0])
		ok("brave_blank" in rules_of(pull(r, 3, "blank")), "from chamber %d" % t[1])


func test_knowing_isnt_brave() -> void:
	var r := ref()
	item(r, 0, GameItems.PHONE, {"phone_index": 6, "phone_shell": "live"})
	clicks(r, [1, 2, 3, 1])
	eq(rules_of(pull(r, 0, "blank")), [], "they knew it was the sixth")


func test_six_clicks_in_a_row() -> void:
	var r := ref()
	clicks(r, [0, 0, 0, 0, 0, 1])
	load_up(r)
	eq(find(pull(r, 0, "blank"), "untouchable").handout, {"kind": "sip", "count": 3})
	load_up(r)
	eq(rules_of(pull(r, 0, "blank")), [], "count again")
	clicks(r, [1])
	eq(find(pull(r, 1, "live"), "untouchable"), {}, "a bang breaks it")


# --- Items ---------------------------------------------------------------------------------------------------

func test_whoever_knew_drinks_too() -> void:
	var r := ref()
	item(r, 0, GameItems.PHONE, {"phone_index": 3, "phone_shell": "live"})
	clicks(r, [0])
	item(r, 1, GameItems.PHONE, {"phone_index": 3, "phone_shell": "blank"})
	pull(r, 1, "blank")
	eq(drinks_of(find(pull(r, 2, "live"), "silent_witness")), {0: "sip:1"}, "the phone told them")
	load_up(r)
	item(r, 0, GameItems.PHONE, {"phone_index": 4, "phone_shell": "live"})
	clicks(r, [0])
	item(r, 1, GameItems.PHONE, {"phone_index": 3, "phone_shell": "live"})
	clicks(r, [1, 2])
	eq(drinks_of(find(pull(r, 3, "live"), "silent_witness")), {0: "sip:1", 1: "sip:1"}, "one call for all of them")
	load_up(r)
	item(r, 1, GameItems.PHONE, {"phone_index": 3, "phone_shell": "blank"})
	clicks(r, [0, 1])
	eq(find(pull(r, 2, "blank"), "silent_witness"), {}, "nothing happened")
	r = ref()
	item(r, 2, GameItems.PHONE, {"phone_index": 3, "phone_shell": "live"})
	clicks(r, [0, 1])
	eq(find(pull(r, 2, "live"), "silent_witness"), {}, "not if it's you: you've had enough")


func test_the_mirror_is_knowing() -> void:
	var r := ref()
	clicks(r, [0, 1, 2, 3])
	item(r, 1, Own.DENTISTS_MIRROR, {"chamber": "blank"})
	eq(rules_of(pull(r, 1, "blank")), [], "1 in 2, but they'd looked: not brave")
	r = ref()
	eq(rules_of(item(r, 0, Own.DENTISTS_MIRROR, {"chamber": "live"})), [], "looking costs nothing")
	item(r, 0, Own.BAD_PENNY) # heads: it passes them by
	eq(drinks_of(find(pull(r, 1, "live"), "silent_witness")), {0: "sip:1"}, "they saw it coming, and said nothing")


func test_the_remote_sends_it_back() -> void:
	var r := ref()
	eq(drinks_of(find(item(r, 1, GameItems.REMOTE, {"next_socket": 2, "next_after": 0}), "reversal")), {0: "sip:1"}, "the one who just went")
	eq(rules_of(item(r, 1, GameItems.REMOTE, {"next_socket": 0, "next_after": 0})), [], "two left: nothing changes")


func test_courage_still_drinks_the_pot() -> void:
	var r := ref()
	clicks(r, [0, 1])
	eq(rules_of(pull(r, 2, "live", {"saved": true})), ["the_pot", "liquid_courage"])
	eq(rules_of(r.handle({"type": "round_won", "winner": 2, "health": 2, "max_health": 2})), ["clean_sweep"], "and not a scratch")


func test_the_last_charge() -> void:
	var r := ref()
	pull(r, 0, "blank")
	eq(rules_of(pull(r, 1, "live", {"target_health_after": 0})), ["the_pot", "flatline"])
