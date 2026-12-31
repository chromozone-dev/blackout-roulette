## One multiplayer match: who's here and has the mod, which mutations are in play, and the packets
## between host and players. Made when the match loads and gone with it, so nothing carries over.
##
## A gamemode with turns of its own talks through tell() (the host to players, "gamemode") and ask() (a player
## to the host, "ask").
##
## The host decides, everyone else shows. Players say what they have ("ack") until the host has
## heard them. The host answers every change with the whole picture ("state"): what's in play and what
## each mutation shares. Mutations send anything else through send().
##
## Which gamemode is the host's word too. A client starts out with the usual one and changes over when
## the host's says otherwise.
##
## Knows no gamemode or mutation by name. Added under the match's scene (mp_main).
extends Node

const Roster = preload("roster.gd")
const Heads = preload("heads.gd")
const Hud = preload("hud.gd")
const PACKET_CATEGORY := "BlackoutRoulette"

## How long the host holds the first round for players who haven't said they have the mod.
const WAIT_FOR_PLAYERS_MSEC := 8000
const GAMEMODE := "gamemode" # its report()'s place among the mutations'

var mod # blackout_roulette.gd
var table
var settings
var hud
var dev
var rng: RandomNumberGenerator
var args: Dictionary
var base_dir := ""

var heads := Heads.new() # where everyone's looking
var mode             # sdk/gamemode.gd
var mutations: Array = [] # sdk/mutation.gd: every one that supports the mode, in catalog order

var prepared := false # every mutation is ready on this machine
var started := false  # the first load is in
var open := false     # the host's decisions are final and known here
var everyone_has_mod := false # host: as far as it has heard

var _modes := {}      # gamemode id -> script
var _mutation_scripts := {}
var _refused := ""    # host: the title of the gamemode that couldn't be played
var _settled := false # host: what's in play won't change any more
var _missing: Array = [] # host: steam ids without the same mod
var _acks := {}       # host: steam id -> {build, reports: {mutation id: report()}}
var _acked := false   # client: the host has our ack
var _heard := false   # client: the host runs the mod
var _host_build := "" # client: which one
var _own_customization := {} # host: the match customization before tune()


## `modes` and `mutation_scripts`: from catalog.gd, {id: script}. The first mode is the one to fall back on.
func setup(the_mod, mode_id: String, modes: Dictionary, mutation_scripts: Dictionary) -> void:
	name = "blackout roulette"
	mod = the_mod
	table = mod.table
	settings = mod.settings
	hud = mod.hud
	dev = mod.dev
	rng = mod.rng
	args = mod.args
	base_dir = mod.base_dir
	_modes = modes
	_mutation_scripts = mutation_scripts
	heads.session = self
	add_child(heads)
	_make(mode_id)


func _make(mode_id: String) -> void:
	mode = _modes[mode_id].new()
	mode.session = self
	for id in _mutation_scripts:
		var m = _mutation_scripts[id].new()
		var adapter_script = m.ADAPTERS.get(mode.INFO.id)
		if adapter_script == null: # it doesn't work with this gamemode
			continue
		m.id = id
		m.session = self
		m.adapter = adapter_script.new()
		m.adapter.session = self
		m.adapter.mutation = m
		m.adapter.mode = mode
		mutations.append(m)
		mode.adapters.append(m.adapter)


func _ready() -> void:
	if not await _get_ready():
		return
	if is_host():
		update()
	else:
		_ack_until_heard()


## False if the gamemode changed meanwhile: whoever changed it sees to the rest.
func _get_ready() -> bool:
	var now = mode
	mode.enter()
	await mode.prepare()
	if mode != now:
		return false
	for m in mutations:
		await m.prepare()
		if mode != now:
			return false
	prepared = true
	return true


## Another gamemode, and the mutations again with their adapters for it.
func change_mode(id: String) -> bool:
	if mode.INFO.id == id or not _modes.has(id):
		return false
	log_line("gamemode: %s" % _modes[id].INFO.title)
	prepared = false
	_set_playing([])
	mode.leave()
	for m in mutations:
		m.retire()
	_let_go()
	_make(id)
	return await _get_ready()


func _exit_tree() -> void:
	if not _own_customization.is_empty():
		table.vars().active_match_customization_dictionary = _own_customization
	if is_inside_tree():
		_show_screens(true)
	_let_go()


func _let_go() -> void:
	for m in mutations: # they point at each other: let go, or they'd never be freed
		m.adapter.mode = null
		m.adapter.mutation = null
		m.adapter = null
	mode.adapters.clear()
	mutations.clear()


func _process(delta: float) -> void:
	_show_screens(not table.menu_open())
	mode.tick(delta)


## The game's own menu (Esc) is drawn under everything of ours, so while it's open there's nothing of ours.
func _show_screens(on: bool) -> void:
	for screen in get_tree().get_nodes_in_group(Hud.SCREENS):
		screen.visible = on


func _input(event: InputEvent) -> void:
	if mode.input(event):
		get_viewport().set_input_as_handled()


# --- For gamemodes and mutations --------------------------------------------------------------------

func is_host() -> bool:
	return table.is_host()


func log_line(msg: String) -> void:
	mod.log_line(msg)


## Our files, next to blackout_roulette.gd.
func path(file: String) -> String:
	return base_dir.path_join(file)


## The scripts of every gamemode and mutation, played or not: what brings new items (new_items()).
func makers() -> Array:
	return _modes.values() + _mutation_scripts.values()


func mutation(id: String):
	for m in mutations:
		if m.id == id:
			return m
	return null


func has(id: String) -> bool:
	var m = mutation(id)
	return m != null and m.on


## The mutations in play.
func playing() -> Array:
	return mutations.filter(func(m): return m.on)


func playing_ids() -> Array:
	return playing().map(func(m): return m.id)


## Host: what every other modded player reported for this mutation (or GAMEMODE): {steam id: report()}.
func reports(id: String) -> Dictionary:
	var out := {}
	for steam_id in _acks:
		var r = _acks[steam_id].reports.get(id, {}) if _acks[steam_id].mode == mode.INFO.id else {}
		out[steam_id] = r if r is Dictionary else {}
	return out


## Host: whether something every player needs the mod for can go in (sdk/roster.gd's modes).
func decide(roster_mode: String) -> Dictionary:
	var members: Array = table.steam().LOBBY_MEMBERS.map(func(m): return int(m.steam_id))
	var builds := {}
	for id in _acks:
		builds[id] = _acks[id].build
	return Roster.decide(roster_mode, mod.build, int(table.steam().HOST_ID), members, builds, bool(table.vars().mp_debugging))


## The other players with exactly this mod, by Steam id. All a client knows about is the host.
func same_mod() -> Array:
	if is_host():
		return _acks.keys().filter(func(id): return _acks[id].build == mod.build)
	return [int(table.steam().HOST_ID)] if _host_build == mod.build else []


## Which seat that's from, or -1.
func socket_of(steam_id: int) -> int:
	for p in table.all_props():
		if int(p.user_id) == steam_id:
			return int(p.socket_number)
	return -1


## Host: the names of the players who don't have the same mod.
func missing_names() -> String:
	return ", ".join(_missing.map(func(id): return _member_name(int(id))))


## Is the F1 screen over the table?
func menu_open() -> bool:
	return mod.rules_menu.is_open()


## Calls `what` in `seconds`, unless the match is gone by then.
func later(seconds: float, what: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(_run.bind(what))


func _run(what: Callable) -> void:
	what.call()


## Host: to everyone's copy of a mutation (its receive()).
func send(id: String, alias: String, payload: Dictionary) -> void:
	_broadcast("mutation", {"mutation": id, "about": alias, "payload": payload})


## Host: to everyone's copy of the gamemode (its receive()), this machine's too, or only to whoever sits at `socket`.
func tell(about: String, payload: Dictionary, socket := -1) -> void:
	var packet := {"mode": mode.INFO.id, "about": about, "payload": payload}
	var mine: bool = socket == table.local_socket()
	if socket < 0:
		_broadcast("gamemode", packet)
	elif not mine:
		var p = table.props(socket)
		if p != null:
			_send(int(p.user_id), "gamemode", packet, "host")
	if socket < 0 or mine:
		mode.receive(about, payload)


## A player: to the host's copy of the gamemode (its asked()).
func ask(about: String, payload: Dictionary) -> void:
	if is_host():
		mode.asked(table.local_socket(), about, payload)
	else:
		_send(int(table.steam().HOST_ID), "ask", {"mode": mode.INFO.id, "about": about, "payload": payload}, "client")


# --- The match, step by step --------------------------------------------------------------------------

## Host: who's here changed. Settle what can be settled and tell everyone.
func update() -> void:
	if not is_host() or not table.in_match():
		return
	var d := decide(Roster.AUTO)
	everyone_has_mod = d.everyone or settings.items == Roster.ON
	_missing = d.missing + d.mismatched
	if not _settled:
		_set_playing(in_play(settings.mutations))
	if prepared:
		mode.on_roster()
		for m in mutations:
			m.on_roster()
	_send_state()


## The host's choice, less what can't be played with these players or in this gamemode.
func in_play(wanted: Array) -> Array:
	return mutations.filter(func(m): return m.id in wanted and (everyone_has_mod or not m.INFO.everyone)).map(func(m): return m.id)


## Host, before the game rolls a round's charges and items. Before the first one, settles what's in
## play: if something needs everyone, waits a moment for the players who haven't answered yet (the
## game starts 2 seconds after the scene loads). Then fills in the match settings that suit it, for
## this match only.
func before_round() -> void:
	if _settled or not is_host():
		return
	if mode.INFO.everyone or mutations.any(func(m): return m.id in settings.mutations and m.INFO.everyone):
		var deadline := Time.get_ticks_msec() + WAIT_FOR_PLAYERS_MSEC
		while not everyone_has_mod and table.in_match() and Time.get_ticks_msec() < deadline:
			await get_tree().create_timer(0.1).timeout
		if not table.in_match():
			return
	if mode.INFO.everyone and not everyone_has_mod:
		_refused = mode.INFO.title
		await change_mode(_modes.keys()[0])
	update()
	_settled = true
	var custom: Dictionary = table.vars().active_match_customization_dictionary
	if not custom.is_empty():
		_own_customization = custom
		table.vars().active_match_customization_dictionary = mode.tune(custom, settings.recommended_settings and not settings.in_the_lobby)


## Everyone, from the gamemode: the first round is under way.
func begin() -> void:
	started = true
	if not is_host():
		later(8.0, _warn_if_host_unmodded)
		return
	for m in playing():
		m.begin()
	open = true
	_send_state()
	_show_banner()
	_show_notes()


func match_ended() -> void:
	dev.touch()
	log_line("match over")
	for m in playing():
		m.on_match_end()
	dev.on_match_end()


func _set_playing(ids: Array) -> void:
	if ids == playing_ids():
		return
	for m in mutations:
		var on: bool = m.id in ids
		if on == m.on:
			continue
		m.on = on
		if on:
			m.adapter.enter()
		else:
			m.adapter.leave()
	log_line("mutations: %s" % (_titles(ids) if not ids.is_empty() else "none"))


# --- Network --------------------------------------------------------------------------------------------

## From the packet manager hook. `sender`: the Steam id it came from (meaningless for local pipes).
func receive(dict: Dictionary, sender: int = 0) -> void:
	dev.touch()
	var alias := String(dict.get("packet alias", ""))
	if is_host():
		if alias == "ack" and sender != 0 and int(dict.get("steam_id", 0)) == sender:
			_on_ack(dict, sender)
		elif alias == "ask" and sender != 0 and _is_for_mode(dict):
			var from := socket_of(sender) # who it is, is who sent it, whatever it says
			if from >= 0:
				mode.asked(from, String(dict.get("about", "")), dict.payload)
		return
	match alias:
		"state":
			_on_state(dict)
		"mutation":
			var m = mutation(String(dict.get("mutation", "")))
			if m != null and m.on and dict.get("payload") is Dictionary:
				m.receive(String(dict.get("about", "")), dict.payload)
		"gamemode":
			if _is_for_mode(dict):
				mode.receive(String(dict.get("about", "")), dict.payload)
		"hello": # 0.5 and older
			_heard = true
			hud.show_note("The host has an older Blackout Roulette. Everyone needs the same version.", 10.0)


func _is_for_mode(dict: Dictionary) -> bool:
	return dict.get("mode", "") is String and dict.get("mode", "") == mode.INFO.id and dict.get("payload") is Dictionary


func _on_ack(dict: Dictionary, sender: int) -> void:
	var build := String(dict.get("build", dict.get("version", "?")))
	if not _acks.has(sender):
		log_line("%s has Blackout Roulette %s" % [_member_name(sender), build])
	_acks[sender] = {"build": build, "mode": String(dict.get("mode", "")), "reports": dict.get("reports", {}) if dict.get("reports", {}) is Dictionary else {}}
	update()


func _on_state(dict: Dictionary) -> void:
	_heard = true
	_host_build = str(dict.get("build", ""))
	var acked: Array = dict.get("acked", []) if dict.get("acked", []) is Array else []
	_acked = int(table.steam().STEAM_ID) in acked.map(func(i): return int(i))
	var ids: Array = dict.get("mutations", []) if dict.get("mutations", []) is Array else []
	if String(dict.get("mode", mode.INFO.id)) != mode.INFO.id:
		_acked = false
		if await change_mode(String(dict.mode)):
			_ack_until_heard() # what we have for this one; the host answers with its state
		return
	_set_playing(mutations.map(func(m): return m.id).filter(func(id): return id in ids))
	var shared: Dictionary = dict.get("shared", {}) if dict.get("shared", {}) is Dictionary else {}
	for m in playing():
		m.take(shared.get(m.id, {}) if shared.get(m.id, {}) is Dictionary else {})
	if bool(dict.get("open", false)) and not open:
		open = true
		log_line("the host runs Blackout Roulette %s" % dict.get("version", "?"))
		_show_banner()


func _send_state() -> void:
	var shared := {}
	for m in playing():
		shared[m.id] = m.share()
	_broadcast("state", {
		"version": mod.VERSION, "build": mod.build, "mode": mode.INFO.id, "acked": _acks.keys().filter(func(id): return _acks[id].mode == mode.INFO.id), "mutations": playing_ids(), "shared": shared, "open": open,
	})


## Client: tell the host we're here until it confirms (packets can beat the host's scene load).
func _ack_until_heard() -> void:
	var now = mode
	for i in 20:
		if _acked or mode != now or not table.in_match():
			return
		_ack()
		await get_tree().create_timer(1.5).timeout
	if not _acked:
		log_line("the host never confirmed our ack (it may not have the mod)")


func _ack() -> void:
	var said := {GAMEMODE: mode.report()}
	for m in mutations:
		said[m.id] = m.report()
	_send(int(table.steam().HOST_ID), "ack", {
		"version": mod.VERSION, "build": mod.build, "steam_id": int(table.steam().STEAM_ID), "mode": mode.INFO.id, "reports": said,
	}, "client")


func _broadcast(alias: String, payload: Dictionary) -> void:
	_send(0, alias, payload, "host") # does nothing in bot mode (no peers)


## On the game's own channel; its packet manager hook hands them to receive() at the other end.
func _send(to: int, alias: String, payload: Dictionary, from: String) -> void:
	var packets = table.packets()
	if packets == null:
		return
	var dict := {"packet category": PACKET_CATEGORY, "packet alias": alias, "sent_from": from, "packet_id": -1}
	dict.merge(payload)
	packets.send_p2p_packet(to, dict)


func _member_name(steam_id: int) -> String:
	for p in table.all_props():
		if int(p.user_id) == steam_id:
			return String(p.user_name)
	return str(steam_id)


# --- On screen --------------------------------------------------------------------------------------------

func _titles(ids: Array) -> String:
	return " + ".join(ids.map(func(id): return mutation(id).INFO.title))


func _show_banner() -> void:
	var own: Array = mode.banner()
	if playing().is_empty() and own.is_empty():
		return
	var top := "BLACKOUT ROULETTE"
	var lines := own.duplicate()
	for m in playing():
		var b: Dictionary = m.banner()
		if b.tag != "":
			top += " · " + b.tag
		lines.append_array(b.lines)
	hud.show_card({"id": "banner", "title": " + ".join(([mode.INFO.title] if not own.is_empty() else []) + playing().map(func(m): return m.INFO.title)), "detail": "\n".join([top] + lines)})


## Host: what isn't in this match and why, or else what the mutations have to say.
func _show_notes() -> void:
	if _refused != "":
		hud.show_note("%s needs everyone to have the same Blackout Roulette (not: %s). Playing %s instead." % [_refused.capitalize(), missing_names(), mode.INFO.title.capitalize()], 10.0)
		return
	var left_out: Array = settings.mutations.filter(func(id): return mutation(id) != null and not has(id))
	if not left_out.is_empty():
		hud.show_note("%s is off this match: not everyone has the same Blackout Roulette (%s)." % [_titles(left_out).capitalize(), missing_names()], 10.0)
		return
	for m in playing():
		if m.note() != "":
			hud.show_note(m.note(), 10.0)
			return


func _warn_if_host_unmodded() -> void:
	if not _heard and table.in_match():
		log_line("no word from the host: they aren't running Blackout Roulette")
		hud.show_note("The host isn't running Blackout Roulette, so it's the ordinary game this match.", 10.0)
