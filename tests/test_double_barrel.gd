extends "res://tests/test_case.gd"

const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const Barrels = preload("res://mod/mutations/double_barrel/buckshot/barrels.gd")
const Gun = preload("res://mod/mutations/double_barrel/gun/double_barrel_gun.gd")
const BarrelTracker = preload("res://mod/mutations/double_barrel/buckshot/barrel_tracker.gd")
const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")

const L := Barrels.LEFT
const R := Barrels.RIGHT
const BOTH := Barrels.BOTH


func gun(queue: Array) -> Barrels:
	var b := Barrels.new()
	b.load_shells()
	ok(queue.size() == 2, "two shells")
	return b


func ask_shot(barrel, shooter := 0) -> Dictionary:
	return {"packet alias": "shoot user request", "sent_from_socket": shooter, Barrels.KEY: barrel}


func ask_item(id: int, barrel) -> Dictionary:
	return {"packet alias": "interact with item request", "sent_from_socket": 0, "item_id": id, Barrels.KEY: barrel}


## What the game would answer a shot with, read off the front of the queue like it does.
func answer_shot(queue: Array) -> Dictionary:
	return {"packet alias": "shoot user", "shooter_shell": queue[0], "shooter_sequence_length_after_eject": queue.size() - 1, "ending_turn_after_shot": false}


# --- The host's side ---------------------------------------------------------------------------

func test_the_chosen_barrel_fires() -> void:
	var q := ["blank", "live"]
	var b := gun(q)
	b.begin(ask_shot(R), q)
	var a := answer_shot(q)
	ok(b.stamp(a, q), "stamped")
	b.end()
	eq([a.shooter_shell, a[Barrels.KEY], a[Barrels.LIVES_KEY]], ["live", R, 1], "the right barrel's live")
	eq([a.shooter_sequence_length_after_eject, a.ending_turn_after_shot], [0, true], "only a blank left: reload")
	q.pop_front()
	b.removed(R, q)
	eq(q, [], "the blank goes with it")


func test_a_blank_leaves_the_live_in_the_other_barrel() -> void:
	var q := ["live", "blank"]
	var b := gun(q)
	b.begin(ask_shot(R), q)
	var a := answer_shot(q)
	b.stamp(a, q)
	b.end()
	eq([a.shooter_shell, a.shooter_sequence_length_after_eject, a.ending_turn_after_shot], ["blank", 1, false], "play goes on")
	q.pop_front()
	b.removed(R, q)
	eq(q, ["live"], "the live is still in")
	b.begin(ask_shot(R), q) # the empty one: falls back to the loaded barrel
	a = answer_shot(q)
	b.stamp(a, q)
	eq([a.shooter_shell, a[Barrels.KEY]], ["live", L], "left is all there is")


func test_both_barrels_once_a_round() -> void:
	var q := ["blank", "live"]
	var b := gun(q)
	b.begin(ask_shot(BOTH, 2), q)
	var a := answer_shot(q)
	b.stamp(a, q)
	b.end()
	eq([a.shooter_shell, a[Barrels.KEY], a[Barrels.LIVES_KEY], a.shooter_sequence_length_after_eject], ["live", BOTH, 1, 0], "a sure hit, and empty")
	q.pop_front()
	b.removed(BOTH, q)
	b.spend(BOTH, 2)
	eq([q, b.loaded], [[], [false, false]], "both gone")
	q = ["blank", "live"]
	b.load_shells()
	ok(not b.can_fire_both(2), "not again this round")
	ok(b.can_fire_both(1), "someone else can")
	b.begin(ask_shot(BOTH, 2), q)
	a = answer_shot(q)
	b.stamp(a, q)
	eq(a[Barrels.KEY], L, "asked anyway: one barrel")
	b.new_round()
	ok(b.can_fire_both(2), "a new round")


func test_two_lives_both_hit() -> void:
	var q := ["live", "live"] # someone inverted the blank
	var b := gun(q)
	b.begin(ask_shot(BOTH), q)
	var a := answer_shot(q)
	b.stamp(a, q)
	eq(a[Barrels.LIVES_KEY], 2, "both live")
	b.end()
	b.begin(ask_shot(L), q)
	a = answer_shot(q)
	b.stamp(a, q)
	eq(a.shooter_sequence_length_after_eject, 1, "one live fired, the other keeps the gun loaded")


func test_items_work_on_the_chosen_barrel() -> void:
	var q := ["blank", "live"]
	var b := gun(q)
	b.begin(ask_item(GameItems.MAGNIFIER, R), q)
	eq(q[0], "live", "the glass looks at the right barrel")
	var a := {"packet alias": "interact with item", "item_id": GameItems.MAGNIFIER, "ending_turn_after_item_use": false}
	ok(b.stamp(a, q), "stamped")
	eq([a[Barrels.KEY], a.ending_turn_after_item_use], [R, false], "and says so")
	b.end()
	b.begin(ask_item(GameItems.BEER, R), q)
	a = {"packet alias": "interact with item", "item_id": GameItems.BEER, "ending_turn_after_item_use": false}
	b.stamp(a, q)
	ok(a.ending_turn_after_item_use, "racking the live ends the turn: the gun reloads")
	b.end()
	b.begin(ask_item(GameItems.BEER, L), q)
	a = {"packet alias": "interact with item", "item_id": GameItems.BEER, "ending_turn_after_item_use": false}
	b.stamp(a, q)
	eq([q, a.ending_turn_after_item_use], [["blank", "live"], false], "racking the blank doesn't")


func test_other_packets_are_left_alone() -> void:
	var q := ["blank", "live"]
	var b := gun(q)
	var smoke := ask_item(4, R)
	smoke.erase(Barrels.KEY)
	b.mark_request(smoke)
	ok(not smoke.has(Barrels.KEY), "cigarettes have no barrel")
	b.begin(smoke, q)
	eq(q, ["blank", "live"], "order untouched")
	ok(not b.stamp({"packet alias": "shoot user"}, q), "nothing being answered")
	b.begin(ask_shot("left"), q) # nonsense from a client
	eq(q, ["blank", "live"], "a bad choice is the left barrel")


# --- The player's side ---------------------------------------------------------------------------

func test_choices() -> void:
	var b := gun(["live", "blank"])
	eq(b.choices(0, false), [L, R], "both barrels at once needs the gun in hand")
	eq(b.choices(0, true), [L, R, BOTH], "with the gun")
	b.select(1, 0, true)
	b.select(1, 0, true)
	eq(b.selected, BOTH, "left, right, both")
	b.select(0, 0, false)
	eq(b.selected, L, "put the gun down: back to one")
	b.spend(L)
	b.select(0, 0, true)
	eq([b.selected, b.choices(0, true)], [R, [R]], "only the loaded barrel is left")


# --- The odds --------------------------------------------------------------------------------------

func tracker() -> BarrelTracker:
	var t := BarrelTracker.new()
	t.load_shells(1, 1)
	return t


func test_odds() -> void:
	var t := tracker()
	t.aim(L)
	near(t.p_live(0), 0.5, "even at first")
	t.aim(BOTH)
	near(t.p_live(0), 1.0, "both barrels always have the live")
	t.aim(R)
	t.magnify(0, "blank")
	near(t.p_live(0), 0.0, "checked: blank")
	t.aim(L)
	near(t.p_live(0), 1.0, "so the other one is live")
	ok(t.is_informed(0), "and that counts as checking")
	near(t.p_live(1), 0.5, "nobody else knows")
	t.advance("live")
	t.aim(R)
	near(t.p_live(1), 0.0, "now everybody does")
	ok(not t.is_informed(1), "but that's not checking")


func test_odds_with_an_inverter() -> void:
	var t := tracker()
	t.aim(L)
	t.invert(3)
	near(t.p_live(0), 0.5, "still even")
	eq(t.inverted_by, [3], "left was inverted by 3")
	t.aim(BOTH)
	near(t.p_live(0), 0.5, "now it's two lives or two blanks")
	t.aim(R)
	eq(t.inverted_by, [], "right wasn't")
	t.advance("live") # so the live was loaded right, and left's blank is now live
	t.aim(L)
	near(t.p_live(0), 1.0, "two lives")
	t = tracker()
	t.aim(L)
	t.magnify(0, "live")
	t.invert(0)
	near(t.p_live(0), 0.0, "flipped a known live")
	t.aim(R)
	near(t.p_live(0), 0.0, "and the other was the blank all along")


# --- The drinks -------------------------------------------------------------------------------------

func ref() -> Referee:
	var r := Referee.new(Rules.new().standard(), {}, BarrelTracker.new())
	r.set_players([0, 1, 2, 3])
	r.handle({"type": "load", "lives": 1, "blanks": 1, "round_index": 0})
	return r


func shot(r: Referee, shooter: int, target: int, shell: String, barrel: int) -> Array:
	return r.handle({"type": "shot", "shooter": shooter, "target": target, "shell": shell, "sawed": false, "target_health_after": 1, "barrel": barrel, "both": barrel == BOTH})


func test_an_even_bet_is_brave() -> void:
	var c := find(shot(ref(), 1, 1, "blank", R), "brave_blank")
	eq(drinks_of(c).size(), 3, "everyone else drinks at 50%")
	var r := ref()
	r.handle({"type": "item", "user": 1, "item": GameItems.MAGNIFIER, "stolen_from": -1, "chamber": "live", "barrel": L})
	eq(rules_of(shot(r, 1, 1, "blank", R)), [], "not if they checked the other barrel")


func test_both_barrels_cost_a_drink() -> void:
	var calls := shot(ref(), 1, 2, "live", BOTH)
	eq(drinks_of(find(calls, "both_barrels")).keys(), [1], "the shooter pays")
	calls = shot(ref(), 1, 1, "live", BOTH)
	ok(not rules_of(calls).has("hubris"), "no bet in a sure thing")
	ok(find(shot(ref(), 1, 2, "live", L), "both_barrels").is_empty(), "one barrel is free")


# --- The gun ----------------------------------------------------------------------------------------

func test_a_pump_stroke_becomes_open_and_shut() -> void:
	# The game's "user shoot forward": back at 2.25-2.30, forward at 2.55-2.60.
	var keys := Gun.swing_keys([[2.25, 2.74078], [2.3, 1.65096], [2.55, 1.651], [2.6, 2.74078]], 3.3)
	var s := Gun.swings(keys)
	eq(s.map(func(x): return x[1]), [true, false], "opens, then shuts")
	ok(absf(s[0][0] - 2.1) < 0.001 and absf(s[1][0] - 2.55) < 0.001, "when the barrels start to move: %s" % [s])
	ok(s[0][0] + s[0][2] > s[1][0], "the pump's rack is hushed all the way through")


func test_a_long_look_only_hushes_the_ends() -> void:
	var keys := Gun.swing_keys([[1.63, 2.74078], [1.77, 2.36085], [2.59, 2.36085], [2.66, 2.74078]], 3.85)
	var s := Gun.swings(keys)
	eq(s.size(), 2, "one look, open and shut")
	ok(s[0][0] + s[0][2] < s[1][0] - 0.3, "the game's sound is back while you look")


func test_both_barrels_kick_harder_but_as_suddenly() -> void:
	var a := Animation.new()
	a.length = 0.8
	for path in ["gun:position", "gun:rotation"]:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(path))
		for k in [[0.0, 0.0], [0.02, -2.0], [0.13, -2.0], [0.8, 0.0]]:
			a.track_insert_key(t, k[0], Vector3(0, k[1], 0))
	var b := Gun.harder(a, 1.5, 3.0, 2.0)
	eq([b.track_get_key_value(0, 1).y, b.track_get_key_value(1, 1).y], [-3.0, -6.0], "further back, and further up")
	eq(range(4).map(func(k): return snappedf(b.track_get_key_time(0, k), 0.01)), [0.0, 0.02, 0.26, 1.6], "the way back takes longer")
	eq([a.track_get_key_value(0, 1).y, snappedf(b.length, 0.01)], [-2.0, 1.6], "the game's own is untouched")


func test_a_shell_clears_the_receiver() -> void:
	const RADIUS := 0.194 # the game's shell
	var open := Gun.hinge(1.0)
	for back in range(0, 160, 5): # out of the breech, along the open barrel
		for side in [-RADIUS, RADIUS]:
			var p := open * Vector3(Gun.CX, Gun.BREECH - back / 100.0, Gun.AXIS_Z + side)
			ok(p.y > Gun.BREECH or p.z > Gun.RECEIVER_TOP, "clear %.2f back (%.2f, %.2f)" % [back / 100.0, p.y, p.z])
