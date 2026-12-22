extends "res://tests/test_case.gd"

const Pour = preload("res://mod/core/pour.gd")
const Items = preload("res://mod/core/items.gd")
const Referee = preload("res://mod/core/referee.gd")
const Rules = preload("res://mod/core/rules.gd")


func _request(socket := 1, item := Items.MOONSHINE, grid := 3) -> Dictionary:
	return {"packet category": "MP_PacketVerification", "packet alias": "interact with item request",
		"item_socket_number": socket, "local_grid_index": grid, "item_id": item, "stealing_item": false,
		"sent_from_socket": socket, Pour.PACKET_KEY: true}


func _answer(socket := 1, item := Items.MOONSHINE, grid := 3) -> Dictionary:
	return {"packet category": "MP_UserInstanceProperties", "packet alias": "interact with item",
		"item_socket_number": socket, "local_grid_index": grid, "item_id": item, "socket_number": socket}


func test_only_drinks_can_be_poured() -> void:
	for id in [5, 7, 11, 12]:
		ok(Pour.is_valid_request(_request(1, id)), "item %d" % id)
	for id in [1, 2, 3, 4, 6, 8, 9, 10]:
		ok(not Pour.is_valid_request(_request(1, id)), "not item %d" % id)


func test_only_your_own() -> void:
	var r := _request()
	r.item_socket_number = 2
	ok(not Pour.is_valid_request(r), "someone else's")
	r = _request()
	r.stealing_item = true
	ok(not Pour.is_valid_request(r), "a stolen one")


func test_the_answer_is_marked_once_and_only_during_the_request() -> void:
	var pour := Pour.new()
	var packet := _answer()
	ok(not pour.stamp(packet), "nobody asked")
	pour.begin(_request())
	ok(not pour.stamp(_answer(2)), "someone else's item")
	ok(not pour.stamp(_answer(1, Items.MOONSHINE, 4)), "another slot")
	ok(pour.stamp(packet), "marked")
	ok(Pour.is_pour(packet), "says so")
	ok(not pour.stamp(packet), "once")
	pour.end()
	ok(not pour.stamp(_answer()), "over")


func test_an_ordinary_use_is_not_a_pour() -> void:
	ok(not Pour.is_pour(_answer()), "no key")
	var r := _request()
	r.erase(Pour.PACKET_KEY)
	ok(not Pour.is_request(r), "an ordinary request")


func test_referee_charges_a_sip_and_nothing_else() -> void:
	var r := Referee.new(Rules.standard())
	r.set_players([0, 1, 2, 3])
	r.handle({"type": "load", "lives": 1, "blanks": 2, "round_index": 0})
	var calls := r.handle({"type": "pour", "user": 2, "item": Referee.ITEM_BEER})
	eq(rules_of(calls), ["pour_one_out"], "just the one call")
	eq(drinks_of(calls[0]), {2: "sip:1"}, "a sip")
	eq(r.shells.remaining(), 3, "no shell came out")


func test_pouring_is_free_when_the_rule_is_off() -> void:
	var r := Referee.new(Rules.build("standard", {"pour_one_out": {"enabled": false}}))
	r.set_players([0, 1])
	eq(r.handle({"type": "pour", "user": 0, "item": Items.MOONSHINE}), [], "no call")
