extends "res://tests/test_case.gd"
## A host and a client, each with their own session and the real mutations, joined by a wire that
## carries what the game's would. Bots can't cover this: a bot match sends nothing.

const Catalog = preload("res://mod/catalog.gd")
const Settings = preload("res://mod/settings.gd")
const Buckshot = preload("res://mod/modes/buckshot/mode.gd")
const Sdk = preload("res://tests/test_sdk.gd")

const HOST := 1
const CLIENT := 2
const ITEMS := ["moonshine", "liquid_courage", "round_on_the_house"]


class Item:
	extends RefCounted
	var id := 0
	var distribution_enabled := false
	var max_amount_on_table := 1


class GameState:
	extends RefCounted
	var MAIN_item_resource_array := []
	var MAIN_sequence_visible_duration := 4.0
	var MAIN_active_sequence_dict := {}


class Table:
	extends Sdk.FakeTable
	func sockets() -> Array: return [0, 1]
	func local_socket() -> int: return 0 if host else 1


class Seat:
	extends "res://mod/sdk/session.gd"
	var other: Seat
	var sent := []
	func later(_seconds: float, what: Callable) -> void:
		what.call()
	func _warn_if_host_unmodded() -> void: # `later` is now, here
		pass
	func _send(_to: int, alias: String, payload: Dictionary, _from: String) -> void:
		var packet := {"packet alias": alias}
		packet.merge(payload)
		sent.append(alias)
		other.receive(bytes_to_var(var_to_bytes(packet)), HOST if is_host() else CLIENT)


func seat(host: bool) -> Seat:
	var mod := Sdk.FakeMod.new()
	mod.settings = Settings.new()
	mod.table = Table.new()
	mod.table.host = host
	mod.table.gs = GameState.new()
	for id in [5, 7, 11, 12]:
		var item := Item.new()
		item.id = id
		mod.table.gs.MAIN_item_resource_array.append(item)
	var s := Seat.new()
	s.setup(mod, Buckshot, Catalog.MUTATIONS)
	s.mutation("last_call").adapter.installed = ITEMS.duplicate()
	s.prepared = true
	return s


func pair(mutations: Array) -> Array:
	var h := seat(true)
	var c := seat(false)
	h.other = c
	c.other = h
	h.settings.mutations = mutations
	return [h, c]


func done(seats: Array) -> void:
	for s in seats:
		s._exit_tree()
		s.free()


## Client: what _ack_until_heard() says once.
func ack(c: Seat, build := "") -> void:
	var said := {}
	for m in c.mutations:
		said[m.id] = m.report()
	c._send(HOST, "ack", {"version": "1", "build": build if build != "" else c.mod.build, "steam_id": CLIENT, "reports": said}, "client")


func test_a_match_between_two_machines() -> void:
	var seats := pair(["last_call", "double_barrel"])
	var h: Seat = seats[0]
	var c: Seat = seats[1]
	h.update()
	eq(c.playing_ids(), ["last_call"], "the gun waits for everyone")
	ok(not h.mutation("last_call").adapter.items_on, "and so do the drinks")
	ack(c)
	ok(c._acked, "the host heard")
	eq([h.playing_ids(), c.playing_ids()], [["last_call", "double_barrel"], ["last_call", "double_barrel"]], "both, on both")
	eq(c.mutation("last_call").adapter.items_dealt, ITEMS, "the drinks too")
	eq(h.table.gs.MAIN_item_resource_array.map(func(i): return i.distribution_enabled), [false, true, true, true], "in the host's briefcase")
	eq(c.table.gs.MAIN_sequence_visible_duration, 1.2, "the client shows the shells as briefly as the host")
	ok(not c.open, "not started")
	h.begin()
	c.begin()
	ok(c.open, "started")
	var theirs = c.mutation("last_call")
	eq(theirs._rules, h.mutation("last_call")._rules, "the host's rules")
	eq(theirs._dials, {"brave_blank_threshold": 0.5}, "and dials")
	eq(c.hud.cards[-1].title, "LAST CALL + DOUBLE BARREL", "announced")
	done(seats)


func test_calls_reach_everyones_tab() -> void:
	var seats := pair(["last_call"])
	var h: Seat = seats[0]
	var c: Seat = seats[1]
	h.settings.options.last_call.preset = "degenerate"
	h.update()
	ack(c)
	for s in seats: # the same thing happens on every machine; only the host judges it
		s.mode.load_started()
	for s in seats:
		s.mode.shot_landed(s.mode.shot_fired(0, 1, "live", 2, {}))
	ok("mutation" in h.sent, "calls were sent")
	ok(not "mutation" in c.sent, "by the host only")
	for socket in [0, 1]:
		eq(c.mutation("last_call").tab.summary(socket), h.mutation("last_call").tab.summary(socket), "one tab for player %d" % socket)
	ok(c.mutation("last_call").tab.summary(1) != "", "with something on it")
	eq(c.mutation("last_call")._label, "degenerate", "by the host's rules")
	done(seats)


func test_a_different_build_keeps_shared_things_off() -> void:
	var seats := pair(["last_call", "double_barrel"])
	ack(seats[1], "1 (other)")
	seats[0].begin()
	eq(seats[1].playing_ids(), ["last_call"], "no gun")
	ok(not seats[1].mutation("last_call").adapter.items_on, "no drinks")
	ok("DOUBLE BARREL" in seats[0].hud.notes[-1].to_upper(), "the host hears why")
	done(seats)


func test_a_drink_that_didnt_install_somewhere_stays_out() -> void:
	var seats := pair(["last_call"])
	seats[1].mutation("last_call").adapter.installed = ["moonshine"]
	ack(seats[1])
	eq(seats[1].mutation("last_call").adapter.items_dealt, ["moonshine"], "only what both have")
	done(seats)
