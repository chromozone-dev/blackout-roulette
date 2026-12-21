extends "res://tests/test_case.gd"

const Moonshine = preload("res://mod/core/moonshine.gd")
const Lobby = preload("res://mod/core/lobby.gd")
const Referee = preload("res://mod/core/referee.gd")
const Rules = preload("res://mod/core/rules.gd")
const Drinks = preload("res://mod/core/drinks.gd")


func test_moonshine_good_batch_heals_two_up_to_the_cap() -> void:
	eq(Moonshine.outcome(2, 5, 0.1), 2, "+2")
	eq(Moonshine.outcome(4, 5, 0.1), 1, "capped at max")
	eq(Moonshine.outcome(5, 5, 0.49), 0, "already full")


func test_moonshine_bad_batch_never_kills() -> void:
	eq(Moonshine.outcome(3, 5, 0.5), -1, "-1")
	eq(Moonshine.outcome(1, 5, 0.99), 0, "at 1 charge it does nothing")


func test_moonshine_stamps_once() -> void:
	var p := {"packet alias": "interact with item", "item_id": 7}
	ok(Moonshine.is_use_packet(p), "is a moonshine use")
	ok(Moonshine.stamp(p, 2, 4, 0.0), "stamped")
	ok(not Moonshine.stamp(p, 2, 4, 0.9), "second stamp refused")
	eq(Moonshine.delta_of(p), 2, "first roll kept")
	ok(Moonshine.good_of(p), "good batch")
	eq(Moonshine.delta_of({}), 0, "unstamped packet does nothing")
	ok(not Moonshine.is_use_packet({"packet alias": "interact with item", "item_id": 5}), "beer isn't moonshine")


func test_lobby_auto_needs_everyone_on_the_same_version() -> void:
	var members := [100, 200, 300]
	var d := Lobby.decide(Lobby.AUTO, "0.2.0", 100, members, {200: "0.2.0"})
	ok(not d.items, "300 hasn't said hello")
	eq(d.missing, [300], "missing")
	d = Lobby.decide(Lobby.AUTO, "0.2.0", 100, members, {200: "0.2.0", 300: "0.1.0"})
	ok(not d.items, "version mismatch")
	eq(d.mismatched, [300], "mismatched")
	d = Lobby.decide(Lobby.AUTO, "0.2.0", 100, members, {200: "0.2.0", 300: "0.2.0"})
	ok(d.items, "everyone has it")
	ok(Lobby.decide(Lobby.AUTO, "0.2.0", 100, [100], {}).items, "host alone")


func test_lobby_modes_and_bots() -> void:
	ok(Lobby.decide(Lobby.ON, "1", 1, [1, 2], {}).items, "forced on")
	eq(Lobby.decide(Lobby.ON, "1", 1, [1, 2], {}).missing, [2], "forced on still reports who's missing")
	ok(not Lobby.decide(Lobby.OFF, "1", 1, [1], {}, true).items, "off beats bots")
	ok(Lobby.decide(Lobby.AUTO, "1", 1234, [], {}, true).items, "bot match")


func test_referee_moonshine_is_a_shot_with_the_outcome() -> void:
	var r := Referee.new(Rules.standard())
	r.set_players([0, 1, 2])
	var calls := r.handle({"type": "item", "user": 1, "item": 7, "health": 2, "max_health": 4, "moonshine_delta": 2, "moonshine_good": true})
	var c := find(calls, "moonshine")
	ok(not c.is_empty(), "moonshine call")
	eq(drinks_of(c), {1: "shot:1"}, "user takes a shot")
	ok("GAINS 2 CHARGES" in c.detail, c.detail)
	c = find(r.handle({"type": "item", "user": 0, "item": 7, "moonshine_delta": -1}), "moonshine")
	ok("LOSES" in c.detail, c.detail)
	c = find(Referee.new(Rules.casual()).handle({"type": "item", "user": 0, "item": 7, "moonshine_delta": 0}), "moonshine")
	eq(drinks_of(c), {0: "sip:3"}, "casual: 3 sips")
