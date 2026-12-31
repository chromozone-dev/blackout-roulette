extends "res://tests/test_case.gd"

const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const HouseRules = preload("res://tests/house_rules.gd")
const Items = preload("res://mod/mutations/last_call/bar/items.gd")
const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")


func ref(which: String = "usual", lives: int = 2, blanks: int = 1, final_round: bool = false) -> Referee:
	var r := Referee.new(HouseRules.of(Rules.new(), which))
	r.set_players([0, 1, 2, 3])
	r.handle({"type": "load", "lives": lives, "blanks": blanks, "round_index": 0, "final_round": final_round})
	return r


func shot(r: Referee, shooter: int, target: int, shell: String, sawed := false, health_after := 2) -> Array:
	return r.handle({"type": "shot", "shooter": shooter, "target": target, "shell": shell, "sawed": sawed, "target_health_after": health_after})


func item(r: Referee, user: int, id: int, chamber := "live", extra := {}) -> Array:
	var e := {"type": "item", "user": user, "item": id, "stolen_from": -1, "chamber": chamber,
		"health": 2, "max_health": 4, "phone_index": -1, "phone_shell": "", "next_socket": -1}
	e.merge(extra, true)
	return r.handle(e)


# --- Brave Blank (house rule) -------------------------------------------------------------

func test_brave_blank_everyone_else_drinks() -> void:
	var r := ref("usual", 2, 1) # 67% live
	var calls := shot(r, 1, 1, "blank")
	var c := find(calls, "brave_blank")
	ok(not c.is_empty(), "brave blank called")
	eq(drinks_of(c), {0: "sip:2", 2: "sip:2", 3: "sip:2"}, "everyone but the shooter")
	ok(String(c.detail).contains("67%"), "detail shows the odds: " + String(c.detail))


## The same bet, won or lost: Hubris costs at even odds too.
func test_even_odds_are_brave() -> void:
	for load in [[1, 1], [2, 2], [3, 3]]:
		var c := find(shot(ref("usual", load[0], load[1]), 1, 1, "blank"), "brave_blank")
		eq(drinks_of(c), {0: "sip:2", 2: "sip:2", 3: "sip:2"}, "%d live, %d blank" % load)
		ok("50%" in String(c.get("detail", "")), str(c))
	eq(rules_of(shot(ref("usual", 2, 3), 1, 1, "blank")), [], "40% is a fair bet")
	var r := ref("usual", 2, 1)
	shot(r, 0, 2, "live")
	ok(rules_of(shot(r, 1, 1, "blank")).has("brave_blank"), "whatever was in there before")


func test_the_dial_is_for_winning_and_losing() -> void:
	for shell in ["blank", "live"]:
		var r := Referee.new(HouseRules.of(Rules.new()), {"brave_blank_threshold": 0.6})
		r.set_players([0, 1])
		r.handle({"type": "load", "lives": 1, "blanks": 1, "round_index": 0, "final_round": false})
		eq(rules_of(shot(r, 0, 0, shell)), [], "50%% isn't enough: %s" % shell)
		r.handle({"type": "load", "lives": 3, "blanks": 2, "round_index": 0, "final_round": false})
		eq(rules_of(shot(r, 0, 0, shell)), ["brave_blank" if shell == "blank" else "hubris"], "60% is")


func test_the_last_one_and_everyone_knows_its_live() -> void:
	var r := ref("usual", 1, 1)
	shot(r, 0, 2, "blank")
	ok("KNEW" in find(shot(r, 1, 1, "live"), "hubris").detail, "no odds to lose against")


func test_no_brave_blank_after_a_magnifier() -> void:
	var r := ref("usual", 2, 1)
	item(r, 1, GameItems.MAGNIFIER, "blank")
	eq(rules_of(shot(r, 1, 1, "blank")), [], "they checked")


func test_someone_elses_magnifier_doesnt_count() -> void:
	var r := ref("usual", 2, 1)
	item(r, 2, GameItems.MAGNIFIER, "blank")
	ok(rules_of(shot(r, 1, 1, "blank")).has("brave_blank"), "the shooter didn't check")


func test_no_brave_blank_when_the_phone_called_it() -> void:
	var r := ref("usual", 5, 1)
	item(r, 1, GameItems.PHONE, "live", {"phone_index": 2, "phone_shell": "blank"})
	shot(r, 0, 2, "live") # 4 live 1 blank left; player 1's phone said this one is the blank
	eq(rules_of(shot(r, 1, 1, "blank")), [], "phone user knew")


func test_inverter_turns_the_odds_around() -> void:
	var r := ref("usual", 1, 2) # 33% live
	item(r, 1, GameItems.INVERTER)
	# now 67% live from the shooter's view
	ok(rules_of(shot(r, 1, 1, "blank")).has("brave_blank"), "inverted odds are what count")


# --- Hubris ----------------------------------------------------------------------------------

func test_hubris_when_the_odds_said_live() -> void:
	var r := ref("usual", 1, 1)
	var c := find(shot(r, 2, 2, "live"), "hubris")
	eq(drinks_of(c), {2: "sip:1"}, "the shooter drinks")


func test_no_hubris_at_good_odds() -> void:
	var r := ref("usual", 1, 2)
	eq(rules_of(shot(r, 2, 2, "live")), [], "33% live was a fair bet")


# --- Items -----------------------------------------------------------------------------------

func test_beer_is_half_a_drink_and_ejects_the_shell() -> void:
	var r := ref("usual", 1, 2)
	var c := find(item(r, 3, GameItems.BEER, "blank"), "bottoms_up")
	eq(drinks_of(c), {3: "sip:4"}, "beer means half a drink")
	eq(r.shells.blanks, 1, "the ejected blank is gone")


func test_stolen_beer_robs_the_victim_and_the_thief_drinks() -> void:
	var r := ref()
	var calls := item(r, 0, GameItems.BEER, "live", {"stolen_from": 2})
	eq(rules_of(calls), ["pickpocket", "bottoms_up"], "both rules")
	eq(drinks_of(find(calls, "pickpocket")), {2: "sip:1"}, "victim sips")
	eq(drinks_of(find(calls, "bottoms_up")), {0: "sip:4"}, "thief drinks")


func test_smokers_cough_only_at_full_health() -> void:
	var r := ref()
	eq(rules_of(item(r, 1, GameItems.CIGARETTES, "live", {"health": 3, "max_health": 4})), [], "hurt")
	eq(rules_of(item(r, 1, GameItems.CIGARETTES, "live", {"health": 4, "max_health": 4})), ["smokers_cough"], "full")


func test_remote_hits_whoever_was_up_next() -> void:
	var r := ref()
	eq(drinks_of(find(item(r, 1, GameItems.REMOTE, "live", {"next_socket": 2}), "reversal")), {2: "sip:1"}, "next player")


func test_jammed_player_drinks() -> void:
	var r := ref()
	eq(drinks_of(find(r.handle({"type": "jam", "user": 0, "target": 3}), "jammed")), {3: "sip:1"}, "target")


# --- Saw, deaths, streaks -------------------------------------------------------------------

func test_sawed_off_hit_and_wasted_saw() -> void:
	var r := ref("usual", 2, 2)
	eq(drinks_of(find(shot(r, 0, 1, "live", true), "sawed_off")), {1: "sip:1"}, "victim of the saw")
	eq(drinks_of(find(shot(r, 0, 1, "blank", true), "wasted_saw")), {0: "sip:2"}, "saw wasted on a blank")


func test_flatline_is_a_shot() -> void:
	var r := ref()
	var calls := shot(r, 0, 1, "live", false, 0)
	eq(drinks_of(find(calls, "flatline")), {1: "shot:1"}, "the dead player")
	ok(find(calls, "last_rites").is_empty(), "last rites is off")


## The last round has no next one to be sober for.
func test_dying_in_the_last_round() -> void:
	var rules := HouseRules.of(Rules.new(), "usual", {"flatline": {"kind": "sip"}, "last_orders": {"enabled": true}})
	for t in [["flatline", {"final_round": false}], ["last_orders", {"final_round": true}],
			["last_orders", {"final_round": false, "last_round": true}], ["flatline", {"final_round": false, "last_round": false}]]:
		var r := Referee.new(rules)
		r.set_players([0, 1, 2])
		var e := {"type": "load", "lives": 2, "blanks": 1, "round_index": 0}
		e.merge(t[1])
		r.handle(e)
		eq(rules_of(shot(r, 0, 1, "live", false, 0)).filter(func(id): return id in ["flatline", "last_orders"]), [t[0]], "%s" % [t[1]])
	eq(rules_of(shot(ref("usual", 2, 1, true), 0, 1, "live", false, 0)), ["flatline", "kill_shot"], "with that one off it's like any other")


func test_a_toast_to_the_dead() -> void:
	var r := ref("everything")
	var calls := shot(r, 0, 1, "live", false, 0)
	eq(drinks_of(find(calls, "flatline")), {1: "chug:1"}, "the dead one's")
	eq(drinks_of(find(calls, "last_rites")), {0: "sip:2", 2: "sip:2", 3: "sip:2"}, "toast")


func test_self_own() -> void:
	var r := ref("usual", 1, 2)
	item(r, 2, GameItems.INVERTER)
	var calls := shot(r, 0, 2, "live")
	eq(drinks_of(find(calls, "self_own")), {2: "sip:4"}, "inverted it, then took it")


func test_untouchable_after_three_self_blanks() -> void:
	var r := ref("usual", 1, 5)
	shot(r, 1, 1, "blank")
	shot(r, 1, 1, "blank")
	var c := find(shot(r, 1, 1, "blank"), "untouchable")
	ok(not c.is_empty(), "third self blank")
	eq(c.handout, {"kind": "sip", "count": 3}, "hands out 3 sips")
	eq(c.drinks, [], "nobody is named")


func test_streak_breaks_when_shooting_someone_else() -> void:
	var r := ref("usual", 1, 6)
	shot(r, 1, 1, "blank")
	shot(r, 1, 1, "blank")
	shot(r, 1, 2, "blank")
	ok(find(shot(r, 1, 1, "blank"), "untouchable").is_empty(), "streak reset")


func test_prophecy_needs_someone_elses_phone() -> void:
	var r := ref("everything", 3, 3)
	item(r, 0, GameItems.PHONE, "live", {"phone_index": 2, "phone_shell": "live"})
	shot(r, 1, 2, "blank")
	ok(not find(shot(r, 2, 3, "live"), "prophecy").is_empty(), "the phone saw it")


# --- Rounds ----------------------------------------------------------------------------------

func test_clean_sweep() -> void:
	var r := ref()
	eq(drinks_of(find(r.handle({"type": "round_won", "winner": 2, "health": 4, "max_health": 4}), "clean_sweep")),
		{0: "sip:2", 1: "sip:2", 3: "sip:2"}, "everyone else")
	eq(r.handle({"type": "round_won", "winner": 2, "health": 3, "max_health": 4}), [], "not at full health")


func test_closing_time_doubles_sips_but_not_chugs() -> void:
	var r := ref("everything", 2, 1, true)
	eq(find(r.handle({"type": "load", "lives": 2, "blanks": 1, "round_index": 0, "final_round": true}), "closing_time"), {}, "announced once per round")
	var calls := shot(r, 1, 1, "blank")
	eq(drinks_of(find(calls, "brave_blank")), {0: "sip:6", 2: "sip:6", 3: "sip:6"}, "doubled")
	eq(drinks_of(find(item(r, 0, GameItems.BEER), "bottoms_up")), {0: "chug:1"}, "a chug is a chug")


func test_no_closing_time() -> void:
	var r := ref("usual", 2, 1, true)
	eq(drinks_of(find(shot(r, 1, 1, "blank"), "brave_blank")), {0: "sip:2", 2: "sip:2", 3: "sip:2"}, "not doubled")


func test_closing_time_is_announced_at_the_final_round() -> void:
	var r := Referee.new(HouseRules.of(Rules.new(), "everything"))
	r.set_players([0, 1])
	var calls := r.handle({"type": "load", "lives": 1, "blanks": 1, "round_index": 2, "final_round": true})
	eq(rules_of(calls), ["closing_time"], "announced")
	eq(find(calls, "closing_time").drinks, [], "nobody drinks for the announcement")


func test_sober_is_all_water() -> void:
	var r := ref("sober")
	eq(drinks_of(find(item(r, 0, GameItems.BEER), "bottoms_up")), {0: "water:4"}, "beer becomes water")


# --- Cold Feet, Misfire ---------------------------------------------------------------------

func test_cold_feet_when_a_blank_was_likelier() -> void:
	var r := ref("usual", 1, 2) # 33% live
	var c := find(shot(r, 1, 2, "blank"), "cold_feet")
	eq(drinks_of(c), {1: "sip:1"}, "the shooter drinks")
	ok(String(c.detail).contains("67%"), "detail shows the blank odds: " + String(c.detail))


func test_cold_feet_whatever_the_shell() -> void:
	var r := ref("usual", 1, 2)
	ok(rules_of(shot(r, 1, 2, "live")).has("cold_feet"), "a lucky live still had cold feet")


func test_no_cold_feet_at_even_odds_or_when_checked() -> void:
	eq(rules_of(shot(ref("usual", 1, 1), 1, 2, "blank")), [], "50% is fair game")
	var r := ref("usual", 1, 2)
	item(r, 1, GameItems.MAGNIFIER, "live")
	eq(rules_of(shot(r, 1, 2, "live")), [], "they checked")


func test_misfire_only_when_nothing_else_covers_it() -> void:
	var r := ref("everything", 2, 1) # 67% live: no cold feet
	eq(rules_of(shot(r, 1, 2, "blank")), ["misfire"], "blank at someone else")
	r = ref("everything", 1, 2)
	ok(not rules_of(shot(r, 1, 2, "blank")).has("misfire"), "cold feet already called it")
	r = ref("everything", 2, 1)
	ok(not rules_of(shot(r, 1, 2, "blank", true)).has("misfire"), "wasted saw already called it")
	eq(rules_of(shot(ref("usual", 2, 1), 1, 2, "blank")), [], "off")


# --- First Blood, Kill Shot, By a Thread ------------------------------------------------------

func test_first_blood_once_per_round() -> void:
	var r := ref("everything", 3, 0)
	eq(drinks_of(find(shot(r, 0, 2, "live"), "first_blood")), {2: "sip:2"}, "first charge lost")
	ok(find(shot(r, 1, 3, "live"), "first_blood").is_empty(), "only the first")
	r.handle({"type": "load", "lives": 2, "blanks": 0, "round_index": 1, "final_round": false})
	ok(not find(shot(r, 1, 3, "live"), "first_blood").is_empty(), "again next round")


func test_kill_shot_hands_out() -> void:
	var r := ref("usual", 2, 1)
	var c := find(shot(r, 0, 2, "live", false, 0), "kill_shot")
	eq(int(c.subject), 0, "the shooter")
	eq(c.drinks, [], "nothing on the tab")
	eq(c.handout, {"kind": "sip", "count": 1}, "hands out 1 sip")
	ok(find(shot(ref("usual", 2, 1), 2, 2, "live", false, 0), "kill_shot").is_empty(), "not for shooting yourself")


func test_by_a_thread_on_the_last_charge() -> void:
	var r := ref()
	var c := find(r.handle({"type": "round_won", "winner": 2, "health": 1, "max_health": 4}), "by_a_thread")
	eq(c.handout, {"kind": "sip", "count": 2}, "winner hands out")
	eq(rules_of(r.handle({"type": "round_won", "winner": 2, "health": 2, "max_health": 4})), [], "2 charges is comfortable")


# --- Rules menu ---------------------------------------------------------------------------

func test_overrides_between_keeps_only_changes() -> void:
	var cfg := Rules.new().standard()
	eq(Rules.new().overrides_between("standard", cfg), {}, "nothing changed")
	cfg.flatline.kind = "chug"
	cfg.misfire.enabled = true
	eq(Rules.new().overrides_between("standard", cfg), {"flatline": {"kind": "chug"}, "misfire": {"enabled": true}}, "just the changes")
	eq(Rules.new().build("standard", Rules.new().overrides_between("standard", cfg)), cfg, "round trip")


func test_self_blank_streak_survives_a_reload_but_not_the_round() -> void:
	var r := ref("usual", 1, 2)
	shot(r, 1, 1, "blank")
	shot(r, 1, 1, "blank")
	r.handle({"type": "load", "lives": 1, "blanks": 3, "round_index": 0})
	ok(not find(shot(r, 1, 1, "blank"), "untouchable").is_empty(), "same turn, new load")
	shot(r, 1, 1, "blank")
	shot(r, 1, 1, "blank")
	r.handle({"type": "load", "lives": 1, "blanks": 3, "round_index": 1})
	ok(find(shot(r, 1, 1, "blank"), "untouchable").is_empty(), "new round starts over")


func test_healing_back_to_full_is_not_a_clean_sweep() -> void:
	var won := {"type": "round_won", "winner": 2, "health": 4, "max_health": 4}
	var r := ref("usual", 3, 3)
	shot(r, 1, 2, "live")
	ok(find(r.handle(won), "clean_sweep").is_empty(), "was hit")
	r.handle({"type": "load", "lives": 1, "blanks": 1, "round_index": 1})
	ok(not find(r.handle(won), "clean_sweep").is_empty(), "a new round forgets")
	item(r, 2, Items.MOONSHINE, "live", {"moonshine_delta": -1})
	ok(find(r.handle(won), "clean_sweep").is_empty(), "bad moonshine counts")


func test_bad_moonshine_can_be_the_first_charge_lost() -> void:
	var r := ref("everything", 3, 3)
	item(r, 2, Items.MOONSHINE, "live", {"moonshine_delta": -1})
	ok(find(shot(r, 1, 3, "live"), "first_blood").is_empty(), "already lost one")
