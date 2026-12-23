extends "res://tests/test_case.gd"

const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const Discard = preload("res://mod/sdk/gun/discard.gd")
const Items = preload("res://mod/mutations/last_call/bar/items.gd")
const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")


func _request(socket := 1, item := Items.MOONSHINE, grid := 3) -> Dictionary:
	return {"packet category": "MP_PacketVerification", "packet alias": "interact with item request",
		"item_socket_number": socket, "local_grid_index": grid, "item_id": item, "stealing_item": false,
		"sent_from_socket": socket, Discard.PACKET_KEY: true}


func _answer(socket := 1, item := Items.MOONSHINE, grid := 3) -> Dictionary:
	return {"packet category": "MP_UserInstanceProperties", "packet alias": "interact with item",
		"item_socket_number": socket, "local_grid_index": grid, "item_id": item, "socket_number": socket}


func test_only_drinks_can_be_poured() -> void:
	for id in [5, 7, 11, 12]:
		ok(Discard.is_valid_request(_request(1, id), Items.POURABLE), "item %d" % id)
	for id in [1, 2, 3, 4, 6, 8, 9, 10]:
		ok(not Discard.is_valid_request(_request(1, id), Items.POURABLE), "not item %d" % id)


func test_only_your_own() -> void:
	var r := _request()
	r.item_socket_number = 2
	ok(not Discard.is_valid_request(r, Items.POURABLE), "someone else's")
	r = _request()
	r.stealing_item = true
	ok(not Discard.is_valid_request(r, Items.POURABLE), "a stolen one")


func test_the_answer_is_marked_once_and_only_during_the_request() -> void:
	var discard := Discard.new()
	var packet := _answer()
	ok(not discard.stamp(packet), "nobody asked")
	ok(discard.begin(_request(), Items.POURABLE), "allowed")
	ok(not discard.stamp(_answer(2)), "someone else's item")
	ok(not discard.stamp(_answer(1, Items.MOONSHINE, 4)), "another slot")
	ok(discard.stamp(packet), "marked")
	ok(Discard.is_discard(packet), "says so")
	ok(not discard.stamp(packet), "once")
	discard.end()
	ok(not discard.stamp(_answer()), "over")


func test_an_ordinary_use_is_not_a_pour() -> void:
	ok(not Discard.is_discard(_answer()), "no key")
	var r := _request()
	r.erase(Discard.PACKET_KEY)
	ok(not Discard.is_request(r), "an ordinary request")


func test_referee_charges_a_sip_and_nothing_else() -> void:
	var r := Referee.new(Rules.new().standard())
	r.set_players([0, 1, 2, 3])
	r.handle({"type": "load", "lives": 1, "blanks": 2, "round_index": 0})
	var calls := r.handle({"type": "discard", "user": 2, "item": GameItems.BEER})
	eq(rules_of(calls), ["pour_one_out"], "just the one call")
	eq(drinks_of(calls[0]), {2: "sip:1"}, "a sip")
	eq(r.shells.remaining(), 3, "no shell came out")


func test_pouring_is_free_when_the_rule_is_off() -> void:
	var r := Referee.new(Rules.new().build("standard", {"pour_one_out": {"enabled": false}}))
	r.set_players([0, 1])
	eq(r.handle({"type": "discard", "user": 0, "item": Items.MOONSHINE}), [], "no call")
