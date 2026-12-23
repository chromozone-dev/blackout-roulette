extends "res://tests/test_case.gd"

const Cylinder = preload("res://mod/modes/russian_roulette/cylinder.gd")
const Mode = preload("res://mod/modes/russian_roulette/mode.gd")
const Odds = preload("res://mod/modes/russian_roulette/odds.gd")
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


func test_poses() -> void:
	var keys := [[1.0, Vector3.ZERO, Vector3(0, 0, -1), Vector3.UP], [2.0, Vector3(2, 0, 0), Vector3(1, 0, 0), Vector3.UP]]
	eq(Poses.at(keys, 0.0).origin, Vector3.ZERO)
	ok(Poses.at(keys, 1.5).origin.is_equal_approx(Vector3(1, 0, 0)), "halfway")
	ok((Poses.at(keys, 9.0).basis * Vector3.FORWARD).is_equal_approx(Vector3(1, 0, 0)), "front where it should point")
