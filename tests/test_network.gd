extends "res://tests/test_case.gd"
## A host and a client, each with their own session and the real mutations, joined by a wire that
## carries what the game's would. Bots can't cover this: a bot match sends nothing.

const Catalog = preload("res://mod/catalog.gd")
const Settings = preload("res://mod/settings.gd")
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
	var wire := [] # everything that got to the other one
	var own := ["gun_oil", "loose_round", "bad_penny"] # the revolver's items this machine could install
	func later(_seconds: float, what: Callable) -> void:
		what.call()
	func _warn_if_host_unmodded() -> void: # `later` is now, here
		pass
	func _get_ready() -> bool: # nothing to install into
		mode.enter()
		if "_installed" in mode:
			mode._installed = own.duplicate()
		if mutation("last_call") != null and "installed" in mutation("last_call").adapter:
			mutation("last_call").adapter.installed = ITEMS.duplicate()
		prepared = true
		return true
	func _ack_until_heard() -> void:
		_ack()
	func _send(to: int, alias: String, payload: Dictionary, _from: String) -> void:
		var packet := {"packet alias": alias}
		packet.merge(payload)
		sent.append(alias)
		if to != 0 and to != (CLIENT if is_host() else HOST): # someone else's
			return
		wire.append(packet)
		other.receive(bytes_to_var(var_to_bytes(packet)), HOST if is_host() else CLIENT)


func seat(host: bool, mode := "buckshot") -> Seat:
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
	s.setup(mod, mode, Catalog.MODES, Catalog.MUTATIONS)
	if "installed" in s.mutation("last_call").adapter:
		s.mutation("last_call").adapter.installed = ITEMS.duplicate()
	s.prepared = true
	return s


func pair(mutations: Array, mode := "buckshot") -> Array:
	var h := seat(true, mode)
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
	c._send(HOST, "ack", {"version": "1", "build": build if build != "" else c.mod.build, "steam_id": CLIENT, "mode": c.mode.INFO.id, "reports": said}, "client")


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


func test_every_screen_keeps_the_pot_the_host_calls() -> void:
	var seats := pair(["last_call"], "russian_roulette")
	seats[0].update()
	seats[0].begin()
	var bars := seats.map(func(s): return s.mutation("last_call").adapter)
	var pull := func(who: int, shell: String) -> void:
		for b in bars:
			b.on_shot({"type": "shot", "shooter": who, "target": who, "shell": shell, "target_health_after": 1})
	var pots := func() -> Array: return bars.map(func(b): return b._view._amount.text)
	for b in bars:
		b.on_load({"type": "load", "lives": 1, "blanks": 5, "round_index": 0, "final_round": false})
	pull.call(0, "blank")
	pull.call(1, "blank")
	eq(pots.call(), ["2 SIPS", "2 SIPS"])
	pull.call(0, "live")
	eq(seats[1].mutation("last_call").tab.summary(0), "2 SIPS", "and that's what goes on the tab")
	eq(pots.call(), ["EMPTY", "EMPTY"])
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


func test_the_client_changes_over_to_the_hosts_gamemode() -> void:
	var seats := pair(["last_call"], "russian_roulette")
	var h: Seat = seats[0]
	var c: Seat = seats[1]
	eq([h.mode.INFO.id, c.mode.INFO.id], ["russian_roulette", "buckshot"], "the client doesn't know yet")
	h.update()
	eq(c.mode.INFO.id, "russian_roulette", "now it does")
	ok(c._acked, "and told the host it's ready for it")
	ok(h.everyone_has_mod, "so everyone's in")
	eq([h.playing_ids(), c.playing_ids()], [["last_call"], ["last_call"]], "with the drinking")
	eq(c.mutation("last_call").adapter.items_dealt, ITEMS, "and the drinks in the briefcase")
	eq(c.table.gs.MAIN_sequence_visible_duration, c.mode.SHELL_SHOW, "it's in play here too")
	h.begin()
	c.begin()
	eq(c.hud.cards[-1].title, "RUSSIAN ROULETTE + LAST CALL", "announced")
	eq(c.mutation("last_call").rules(), h.settings.options.last_call.rules("russian_roulette"), "by that game's rules")
	done(seats)


func test_the_revolvers_items_wait_for_everyone() -> void:
	var seats := pair([], "russian_roulette")
	var h: Seat = seats[0]
	h.mode._installed = h.own.duplicate()
	seats[1].own = ["gun_oil", "bad_penny"] # one failed there
	var ours := []
	for id in h.mode.own_items():
		var item := Item.new()
		item.id = id
		h.table.gs.MAIN_item_resource_array.append(item)
		ours.append(item)
	var dealt := func() -> Array: return ours.filter(func(i): return i.distribution_enabled).map(func(i): return i.id)
	h.mode.on_roster()
	eq(dealt.call(), [13, 14, 15], "alone: whatever this machine has")
	h.update()
	eq(seats[1].mode.INFO.id, "russian_roulette")
	eq(dealt.call(), [13, 15], "only what both have")
	h.change_mode("buckshot")
	eq(dealt.call(), [], "they go with the revolver")
	done(seats)


func test_a_gamemode_someone_cant_play_gives_way() -> void:
	var seats := pair(["last_call"], "russian_roulette")
	var h: Seat = seats[0]
	h.mod.build = "1 (other)"
	h.update()
	ok(not h.everyone_has_mod)
	h._refused = h.mode.INFO.title # what before_round() does once it has waited
	h.change_mode("buckshot")
	h.update()
	eq([h.mode.INFO.id, seats[1].mode.INFO.id], ["buckshot", "buckshot"], "both back to the game everyone has")
	eq(h.table.gs.MAIN_sequence_visible_duration, 4.0, "as it was")
	eq(h.playing_ids(), ["last_call"], "with what works in that")
	h.begin()
	ok("Russian Roulette" in h.hud.notes[-1], "the host hears why")
	done(seats)
