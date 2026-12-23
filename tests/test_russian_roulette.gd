extends "res://tests/test_case.gd"

const Cylinder = preload("res://mod/modes/russian_roulette/cylinder.gd")
const Mode = preload("res://mod/modes/russian_roulette/mode.gd")
const Odds = preload("res://mod/modes/russian_roulette/odds.gd")
const Items = preload("res://mod/modes/russian_roulette/items/catalog.gd")
const Poses = preload("res://mod/sdk/fx/poses.gd")
const Sdk = preload("res://tests/test_sdk.gd")


class GameState:
	extends RefCounted
	var MAIN_active_sequence_dict := {}
	var MAIN_active_sequence_dict_send := {}
	var MAIN_active_sequence_index_to_pull := 0
	var MAIN_sequence_visible_duration := 4.0


class Session:
	extends RefCounted
	var args := {}
	var dev := Sdk.FakeDev.new()
	func log_line(_msg: String) -> void: pass
	var table := Sdk.FakeTable.new()
	var rng := RandomNumberGenerator.new()
	func is_host() -> bool: return table.host


func mode() -> Mode:
	var m := Mode.new()
	m.session = Session.new()
	m.session.table.gs = GameState.new()
	return m


func with(chambers: Array) -> Mode:
	var m := mode()
	m.session.table.gs.MAIN_active_sequence_dict = {"sequence_in_shotgun": chambers}
	return m


func test_every_chamber_is_as_likely() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at := [0, 0, 0, 0, 0, 0]
	for i in 6000:
		var c := Cylinder.spun(1, rng)
		eq(c.size(), 6)
		at[c.find("live")] += 1
	ok(at.min() > 880 and at.max() < 1120, "even: %s" % [at])


func test_the_host_may_ask_for_more_rounds() -> void:
	var custom := {"round_property_array": [{"round_index": 0, "shell_load_properties": [
		{"sequence_index": 0, "number_of_lives": -1}, {"sequence_index": 1, "number_of_lives": 2}, {"sequence_index": 2, "number_of_lives": 8}]}]}
	eq([0, 1, 2].map(func(i): return Cylinder.lives_for(custom, 0, i)), [1, 2, 5], "left alone, two, and never all six")
	eq(Cylinder.lives_for({}, 0, 0), 1)


func test_a_load_keeps_its_secret() -> void:
	var m := mode()
	var gs = m.session.table.gs
	m.shape_load(gs)
	eq(gs.MAIN_active_sequence_dict.sequence_in_shotgun.count("live"), 1)
	eq(gs.MAIN_active_sequence_dict_send.sequence_visible, ["live", "blank", "blank", "blank", "blank", "blank"], "always the same to look at")
	ok(not gs.MAIN_active_sequence_dict_send.has("sequence_in_shotgun"), "players aren't told where")


func test_you_can_only_shoot_yourself() -> void:
	var m := with(["blank", "live"])
	var ask := {"packet alias": "shoot user request", "sent_from_socket": 2, "socket_to_shoot": 0}
	ok(m.begin_request(ask))
	eq(ask.socket_to_shoot, 2, "whatever they asked for")
	eq(m.targets(3, [0, 1, 3]), [3])


func test_turns() -> void:
	var m := with(["blank", "live", "blank"])
	eq(m.turn_over(0, true, false), {"passing": false, "empty": false}, "not off the hook without pulling")
	m._pulled = true
	eq(m.turn_over(0, false, false), {"passing": true, "empty": false}, "a click passes it on")
	eq(m.turn_over(0, false, false).passing, false, "for that one turn")
	m = with(["blank", "blank"])
	m._pulled = true
	eq(m.turn_over(0, true, false), {"passing": true, "empty": true}, "nothing left to find: load it")
	m = with(["blank", "live"])
	m._pulled = true
	m._went_off = true
	eq(m.turn_over(0, true, false), {"passing": true, "empty": true}, "it went off: loaded again, whatever else is in there")
	eq(m.turn_over(0, true, false).empty, false, "just that once")


func test_a_bang_ends_the_load() -> void:
	for t in [[["live", "blank", "blank"], 0], [["live", "blank", "live"], 0], [["blank", "blank", "live"], 2], [["blank", "live"], 1]]:
		var shot := {"packet alias": "shoot user", "shooter_sequence_length_after_eject": t[0].size() - 1}
		var m := with(t[0])
		m.stamp(shot)
		m.stamp(shot) # it comes past twice
		eq(shot.shooter_sequence_length_after_eject, t[1], str(t[0]))


class Bar:
	extends "res://mod/sdk/gun/gun_adapter.gd"
	func needs() -> Dictionary: return {"supply": {7: 2}}


func test_the_briefcase_runs_out() -> void:
	var m := mode()
	var bar := Bar.new()
	bar.mutation = {"on": true}
	m.adapters = [bar]
	m.handed_out(4)
	m.handed_out(7)
	m.handed_out(9)
	eq([4, 7, 9].map(m.is_out_of), [true, false, false], "one pack of cigarettes, two of the bar's, any number of inverters")
	m.handed_out(7)
	ok(m.is_out_of(7), "that was the last one")
	bar.mutation.on = false
	ok(not m.is_out_of(7), "not in play, no say")
	m.round_won(0)
	ok(not m.is_out_of(4), "stocked again for the next round")


func test_what_the_phone_gives_away() -> void:
	var o := Odds.new()
	o.load_shells(1, 5)
	o.phone_call(1, 4, "live")
	eq([o.p_live(1), o.is_informed(1)], [0.0, true], "told where it is: safe until then")
	near(o.p_live(0), 1.0 / 6.0, "news to the others")
	ok(not o.is_informed(0))
	for i in 3:
		o.advance("blank")
	eq([o.p_live(1), o.is_informed(1)], [1.0, true], "here it is")
	near(o.p_live(0), 1.0 / 3.0)
	o.load_shells(1, 5)
	o.phone_call(1, 4, "blank")
	near(o.p_live(1), 1.0 / 5.0, "one fewer to worry about")
	ok(not o.is_informed(1), "but they don't know")
	o.invert(0)
	near(o.p_live(1), 4.0 / 5.0, "inverted")


func test_spun_again() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var c := Cylinder.spun_again(["blank", "live"], rng)
	eq([c.size(), c.count("live")], [6, 1], "all six, and the round that was left")
	c = Cylinder.spun_again(["live", "live", "blank"], rng)
	eq([c.size(), c.count("live")], [6, 2])


func test_a_round_slips_in_anywhere_but_in_line() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var seen := {}
	for i in 200:
		var c := ["blank", "blank", "live", "blank"]
		ok(Cylinder.slip_in(c, rng))
		eq([c[0], c.count("live")], ["blank", 2], "not the one about to be pulled")
		seen[c.rfind("live") if c.rfind("live") != 2 else c.find("live")] = true
	eq(seen.size(), 2, "either empty one")
	ok(not Cylinder.slip_in(["blank", "live"], rng), "nowhere to go")
	ok(not Cylinder.slip_in(["blank"], rng))


func test_odds_with_the_revolvers_own_items() -> void:
	var o := Odds.new()
	o.load_shells(1, 5)
	o.advance("blank")
	o.advance("blank")
	near(o.p_live(0), 1.0 / 4.0)
	o.look_at({"type": "item", "item": Items.LOOSE_ROUND})
	near(o.p_live(0), 1.0 / 4.0, "not in this one")
	o.advance("blank")
	near(o.p_live(0), 2.0 / 3.0, "but the next player has it coming")
	o.phone_call(1, 3, "live")
	o.look_at({"type": "item", "item": Items.GUN_OIL})
	near(o.p_live(1), 2.0 / 6.0, "spun: six again, two live, and the phone call's worth nothing")
	ok(not o.is_informed(1))

	o.load_shells(1, 5)
	o.phone_call(1, 4, "blank")
	o.look_at({"type": "item", "item": Items.LOOSE_ROUND})
	o.phone_call(2, 3, "live")
	near(o.p_live(2), 1.0 / 6.0, "that may be the new one: this one's no safer")
	o.advance("blank")
	near(o.p_live(1), 2.0 / 5.0, "nothing there then doesn't mean nothing there now")
	near(o.p_live(2), 1.0 / 4.0, "one of the two is further on")

	o.load_shells(1, 5)
	o.invert(0)
	o.look_at({"type": "item", "item": Items.GUN_OIL})
	near(o.p_live(1), 2.0 / 6.0, "five times out of six the inverter had made another live one")


func penny(m: Mode, heads: bool) -> void:
	m._let_off = heads
	m._owed = 0 if heads else 1


func pull(m: Mode, shell: String) -> Dictionary:
	m._looks = FakeLooks.new()
	m.shell_queue().pop_front()
	m.shot_fired(1, 1, shell, 1, {})
	var out := m.turn_over(1, true, false)
	m._looks.free()
	return out


class FakeLooks:
	extends "res://mod/sdk/gun/revolver/looks.gd"
	func pull(_socket: int, _live: bool) -> void: pass


func test_the_penny() -> void:
	var m := with(["blank", "blank", "blank", "live"])
	penny(m, true)
	eq(m.turn_over(1, false, false), {"passing": true, "empty": false}, "heads: on to the next without a pull")
	eq(m.turn_over(1, false, false).passing, false, "once")
	penny(m, false)
	eq(pull(m, "blank").passing, false, "tails: still their turn")
	eq(pull(m, "blank").passing, true, "and on after the second")
	m = with(["live", "blank"])
	penny(m, false)
	eq(pull(m, "live"), {"passing": true, "empty": true}, "shot on the first: that's it")

	m = with(["blank"])
	m.session.table.host = true
	var heads := 0
	for i in 400:
		var p := {"packet alias": "interact with item", "item_id": Items.BAD_PENNY, "ending_turn_after_item_use": false}
		m.stamp(p)
		var said: bool = p.blackout_penny.heads
		m.stamp(p)
		eq([p.blackout_penny.heads, p.ending_turn_after_item_use], [said, said], "one flip, and heads ends the turn")
		heads += int(said)
	ok(heads > 160 and heads < 240, "fair: %d of 400" % heads)


func test_no_room_for_another_round() -> void:
	var m := with(["blank"])
	var can := range(16).map(func(_i): return false)
	ok(not m.rule_out(0, can), "with chambers to come it can go in")
	m._left = 1
	ok(m.rule_out(0, can) and can[Items.LOOSE_ROUND], "the last one: nowhere to put it")
	ok(not m.rule_out(0, range(11)), "a game without our items")


func test_poses() -> void:
	var keys := [[1.0, Vector3.ZERO, Vector3(0, 0, -1), Vector3.UP], [2.0, Vector3(2, 0, 0), Vector3(1, 0, 0), Vector3.UP]]
	eq(Poses.at(keys, 0.0).origin, Vector3.ZERO)
	ok(Poses.at(keys, 1.5).origin.is_equal_approx(Vector3(1, 0, 0)), "halfway")
	ok((Poses.at(keys, 9.0).basis * Vector3.FORWARD).is_equal_approx(Vector3(1, 0, 0)), "front where it should point")
