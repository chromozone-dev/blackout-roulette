## Blackout Roulette: the "Last Call" drinking-game mode for Buckshot Roulette multiplayer.
##
## Loaded by the game as an autoload named BlackoutRoulette, through an override.cfg next to
## the game's exe (tools/install.ps1 writes it). On startup it swaps a few of the game's
## multiplayer scripts for subclasses (game/hooks) that report what happens at the table.
##
## The host referees: it turns those reports into drink calls (core/referee.gd) and sends them
## to everyone over the game's own P2P channel. Clients only display. Nothing in the game's
## protocol changes, so players without the mod can still join (they just don't see calls).
##
## New items (core/items.gd) are different: everyone needs the mod to see and play them. Modded
## clients tell the host they're here ("ack"); the host only hands items out once everyone in
## the lobby has (core/lobby.gd), and tells everyone whether items are on ("items").
extends Node

const VERSION := "0.5.0" # x-release-please-version
const GAME_VERSION := "v2.2.0.6"
const PACKET_CATEGORY := "BlackoutRoulette"

const Referee = preload("core/referee.gd")
const Tab = preload("core/tab.gd")
const Rules = preload("core/rules.gd")
const Table = preload("game/table.gd")
const Settings = preload("game/settings.gd")
const Hud = preload("game/hud.gd")
const Autoplay = preload("game/autoplay.gd")
const Lobby = preload("core/lobby.gd")
const Build = preload("core/build.gd")
const Moonshine = preload("core/moonshine.gd")
const Items = preload("core/items.gd")
const Courage = preload("core/courage.gd")
const Pour = preload("core/pour.gd")
const Mutations = preload("core/mutations.gd")
const LobbyRow = preload("game/lobby_row.gd")
const Barrels = preload("core/barrels.gd")
const ItemInstaller = preload("game/items/item_installer.gd")
const RulesMenu = preload("game/rules_menu.gd")
const BarrelHud = preload("game/barrel_hud.gd")
const DoubleBarrelGun = preload("game/shotgun/double_barrel_gun.gd")

## Game script -> our subclass of it.
const HOOKS := {
	"res://multiplayer/scripts/MP_PacketManager.gd": "game/hooks/packet_manager.gd",
	"res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd": "game/hooks/shotgun_interaction.gd",
	"res://multiplayer/scripts/user scripts/MP_ItemInteraction.gd": "game/hooks/item_interaction.gd",
	"res://multiplayer/scripts/global scripts/MP_RoundManager.gd": "game/hooks/round_manager.gd",
	"res://multiplayer/scripts/global scripts/MP_WinManager.gd": "game/hooks/win_manager.gd",
	"res://multiplayer/scripts/global scripts/MP_GameStateManager.gd": "game/hooks/game_state.gd",
}

## Seconds from the game event to the callout, so it lands with the animation.
const DELAY := {"load": 1.0, "shot": 0.5, "item": 2.4, "pour": 1.6, "jam": 1.2, "round_won": 2.0}

const LOG_PATH := "user://blackout_roulette.log"

var table: Table
var settings: Settings
var referee: Referee
var tab: Tab = Tab.new()
var hud: Hud
var rules_menu: RulesMenu
## The rules in play this match (for the F1 view): ours as host, the host's hello as client.
var _match_rules := {}
var _match_threshold := 0.5
var _match_label := ""
var _table_blocked := false # clicks on the table are off while the F1 rules are open
var _lobby: Node = null # the multiplayer lobby scene while it's open (F1 edits rules there)
var args := {}
var hooks_ok := 0
var last_activity_msec := 0

## Items: installed on this machine (keys, core/items.gd), and (host's word) in play this match.
var items_installed: Array = []
var items_ready := false # the installer is done with every player
var items_on := false
var _items_in_play: Array = [] # keys the host hands out this match
## Who has Liquid Courage in them (every player tracks it; the host's copy decides).
var courage := Courage.new()
var _courage_round := -1
var pouring := Pour.new() # host: the pour request being answered
var pour_sounds := {}     # item id -> AudioStreamWAV (null: silent)
## Mutations in play this match (core/mutations.gd): the host decides until the first load.
var mutations: Array = []
var _mutations_settled := false
var _everyone_has_mod := false # as far as the host has heard
var barrels := Barrels.new() # Double Barrel: what's loaded, and your choice
var barrel_hud: BarrelHud
var _gun: DoubleBarrelGun = null
## Double Barrel: seconds the loaded shells stay up (the game's own, -1 until known).
const SHELL_SHOW := 1.2
## How long the host holds the first round for players who haven't said they have the mod.
const WAIT_FOR_PLAYERS_MSEC := 8000
var _shell_show_seconds := -1.0
var _own_match_settings := {} # host: the match customization before the mutations' settings
var _match_known := false     # everyone: the host's rules are in, F1 can show them
var _match_open := false      # host: the first load has been announced to everyone
## Game seconds, loads, shots and items since the round began (for the log).
var _pace := {"seconds": 0.0, "loads": 0, "shots": 0, "items": 0}
var _items_reason := ""
var _acks := {}           # host: steam id -> mod build of each modded client
var _ack_items := {}      # host: steam id -> item keys that client installed
var _build := VERSION     # version and fingerprint: must match for the new items
var _acked_by_host := false # client: the host has our ack
var rng := RandomNumberGenerator.new()

var _log: FileAccess
var _hello_received := false
var _loads := 0


func _enter_tree() -> void:
	_log = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	args = _parse_args()
	_build = "%s (%s)" % [VERSION, Build.fingerprint((get_script() as Script).resource_path.get_base_dir())]
	log_line("Blackout Roulette %s starting (built for Buckshot Roulette %s)" % [_build, GAME_VERSION])
	_install_hooks()


func _ready() -> void:
	if args.has("background"): # testing: or the game goes fullscreen as it starts (its menu is up next)
		for n in get_tree().root.find_children("*", "", true, false):
			if "defaultOption_windowed" in n:
				n.defaultOption_windowed = true
	table = Table.new(get_tree())
	settings = Settings.load_or_create()
	if settings.error != "":
		log_line(settings.error)
	log_line("rules: %s preset, brave blank above %d%%" % [settings.preset, roundi(settings.brave_blank_threshold * 100)])
	hud = Hud.new()
	hud.tab_source = tab
	add_child(hud)
	rules_menu = RulesMenu.new()
	rules_menu.version = VERSION
	add_child(rules_menu)
	barrel_hud = BarrelHud.new()
	barrel_hud.mod = self
	add_child(barrel_hud)
	if args.has("mutations"): # testing: --blackout-mutations=last_call,double_barrel (not saved)
		settings.mutations = Mutations.clean(Array(String(str(args.mutations)).split(",")))
	if args.has("screenshots"):
		hud.screenshots_left = 8 if args.screenshots is bool else int(args.screenshots)
		hud.screenshot_tab = true
	if args.has("seed"):
		rng.seed = hash(str(args.seed))
	get_tree().node_added.connect(_on_node_added)
	if args.has("rules-menu"):
		_preview_rules_menu()
	if args.has("speed"): # testing: a faster match
		Engine.time_scale = clampf(float(args.speed), 0.1, 10.0)
	if args.has("bots"):
		_start_bots()


## F1: the rules. In a match, the ones in play (read-only); anywhere else, your own to edit.
func _input(event: InputEvent) -> void:
	if ((event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_X)
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X)):
		_pour_hovered()
		return
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1):
		return
	if rules_menu.is_open():
		rules_menu.close()
	elif table.in_match():
		if not _match_known:
			hud.show_note("No Blackout Roulette rules from the host yet.", 4.0)
		else:
			rules_menu.open_view(_match_rules, _match_threshold, _match_label, _items_in_play, mutations)
	elif _in_lobby():
		rules_menu.open_editor(settings, _lobby)
	else:
		return # main menu, singleplayer: F1 is the game's
	get_viewport().set_input_as_handled()


# --- Reports from the hooks (every client calls these; only the host referees) -----------------

func report_load() -> void:
	_touch()
	_loads += 1
	_refresh_names()
	if table.round_index() != _courage_round:
		_courage_round = table.round_index()
		courage.clear()
		barrels.new_round()
		_pace = {"seconds": 0.0, "loads": 0, "shots": 0, "items": 0}
	_pace.loads += 1
	if _gun != null:
		_gun.reload(barrels.loaded.duplicate())
	barrels.load_shells()
	barrel_hud.on_load()
	if _loads <= 2:
		debug_snapshots("table_load%d" % _loads, [0.2])
	gun_snapshots("table", [1.6, 2.0, 2.15, 2.25, 2.35, 2.45, 2.55, 2.65, 2.75, 2.85, 3.0, 3.15, 3.4])
	if not table.is_host():
		if _loads == 1:
			_warn_if_host_unmodded()
		return
	if not _match_open:
		_announce_match()
	if not _refereeing():
		return
	var counts: Array[int] = table.visible_counts()
	_host_event({
		"type": "load", "lives": counts[0], "blanks": counts[1],
		"round_index": table.round_index(), "final_round": table.is_final_round(),
	})


func report_shot(shooter: int, target: int, shell: String, sawed: bool, saved: bool = false, barrel: int = -1) -> void:
	_touch()
	_pace.shots += 1
	if double_barrel() and barrel >= 0:
		barrel_hud.on_shot(shooter, barrel)
	if not _refereeing():
		return
	var tp = table.props(target)
	_host_event({
		"type": "shot", "shooter": shooter, "target": target, "shell": shell, "sawed": sawed, "saved": saved, "barrel": barrel,
		"target_health_after": int(tp.health_current) if tp != null else 1,
	})


func report_item(user_props, packet: Dictionary) -> void:
	_touch()
	_pace.items += 1
	if double_barrel() and Barrels.of(packet) >= 0:
		barrel_hud.on_item(int(packet.socket_number), int(packet.item_id), Barrels.of(packet))
		if _gun != null and int(packet.item_id) == Barrels.MAGNIFIER:
			_gun.aim(int(packet.socket_number), Barrels.of(packet))
	if not _refereeing():
		return
	var item := int(packet.item_id)
	var user := int(packet.socket_number)
	_host_event({
		"type": "item", "user": user, "item": item,
		"stolen_from": int(packet.item_socket_number) if packet.get("stealing_item", false) else -1,
		"chamber": String(packet.get("current_shell_in_chamber", "")),
		"health": int(user_props.health_current), "max_health": int(user_props.health_on_round_start),
		"phone_index": _to_int(packet.get("phone_verbal_index", -1)),
		"phone_shell": String(packet.get("phone_verbal_shell", "")),
		"next_socket": table.next_turn_socket(user) if item == Referee.ITEM_REMOTE else -1,
		"moonshine_delta": Moonshine.delta_of(packet),
		"moonshine_good": Moonshine.good_of(packet), "barrel": Barrels.of(packet),
	})


func report_pour(user: int, item: int) -> void:
	_touch()
	log_line("%s pours out item %d" % [table.name_of(user), item])
	if _refereeing():
		_host_event({"type": "pour", "user": user, "item": item})


## From the packet manager hook, for every packet the host sends or pipes to itself: stamps
## the host's decisions on the game's packets so every player applies the same result. The
## Moonshine roll goes on its item packet; whether Liquid Courage saves a shot on the shot.
func stamp_item_packet(packet: Dictionary) -> void:
	if not table.is_host():
		return
	if double_barrel() and barrels.stamp(packet, _shell_queue()):
		log_line("%s: %s barrel" % [packet["packet alias"], Barrels.NAMES[Barrels.of(packet)].to_lower()])
	if Courage.is_shoot_packet(packet) and not packet.has(Courage.PACKET_KEY):
		if courage.stamp(packet):
			log_line("liquid courage saves %s" % table.name_of(int(packet.shooter_socket_self)))
		return
	if pouring.stamp(packet):
		# A beer that isn't drunk racks no shell, so it can't end the turn by emptying the gun. Ask
		# again as for an item that never does (a turn that's out of time still ends).
		var gs = table.game_state()
		packet.ending_turn_after_item_use = gs.CheckIfEndingTurnAfterItemUse(Items.MOONSHINE, int(packet.socket_number))
		return
	if Pour.is_pour(packet): # already marked (every packet passes here twice): nothing to roll
		return
	if not Moonshine.is_use_packet(packet) or packet.has(Moonshine.PACKET_KEY):
		return
	var p = table.props(int(packet.get("socket_number", -1)))
	if p == null:
		return
	Moonshine.stamp(packet, int(p.health_current), int(p.health_on_round_start), rng.randf())
	log_line("moonshine for %s: %+d" % [table.name_of(int(packet.socket_number)), Moonshine.delta_of(packet)])


## Host: a player asks to pour a drink out. False: refuse it.
func begin_pour(packet: Dictionary) -> bool:
	if not Pour.is_request(packet) or not table.is_host():
		return true
	if not items_on or not Pour.is_valid_request(packet):
		log_line("refused a pour: %s" % packet)
		return false
	pouring.begin(packet)
	return true


func end_pour(packet: Dictionary) -> void:
	if Pour.is_request(packet):
		pouring.end()


## Host: the game is about to answer this request.
func begin_request(packet: Dictionary) -> bool:
	if double_barrel() and table.is_host():
		var p = table.props(int(packet.get("sent_from_socket", -1)))
		if p != null and p.has_turn and table.current_turn_socket() == int(p.socket_number):
			barrels.begin(packet, _shell_queue())
	return begin_pour(packet)


func end_request(packet: Dictionary) -> void:
	barrels.end()
	end_pour(packet)


## A player's request on its way to the host: say which barrel.
func mark_request(packet: Dictionary) -> void:
	if double_barrel():
		barrels.mark_request(packet)


func report_jam(user: int, target: int) -> void:
	_touch()
	if _refereeing():
		_host_event({"type": "jam", "user": user, "target": target})


func report_round_won(winner: int) -> void:
	_touch()
	barrel_hud.on_round_over()
	log_line("pace: the round took %d s, %d loads, %d shots, %d items" % [_pace.seconds, _pace.loads, _pace.shots, _pace.items])
	if not _refereeing():
		return
	var wp = table.props(winner)
	if wp == null:
		return
	_host_event({
		"type": "round_won", "winner": winner,
		"health": int(wp.health_current), "max_health": int(wp.health_on_round_start),
	})


func on_match_end() -> void:
	_touch()
	_refresh_names()
	var lines: Array[String] = []
	for s in tab.ranking(table.sockets()):
		lines.append("%s: %s" % [table.name_of(s), tab.summary(s) if tab.summary(s) != "" else "clean"])
	log_line("match over. the tab: " + "; ".join(lines))
	get_tree().create_timer(8.5).timeout.connect(func():
		if table.in_match():
			hud.pin_tab(16.0))
	if args.has("quit"):
		get_tree().create_timer(14.0).timeout.connect(func():
			log_line("quitting after the match (--blackout-quit)")
			get_tree().quit())


# --- Network -------------------------------------------------------------------------------

## From the packet manager hook: the host's calls and item status (on clients), and clients'
## acks (on the host). `sender` is the Steam id it came from (meaningless for local pipes).
func receive_packet(dict: Dictionary, sender: int = 0) -> void:
	_touch()
	match String(dict.get("packet alias", "")):
		"ack":
			if table.is_host() and sender != 0 and int(dict.get("steam_id", 0)) == sender:
				var first := not _acks.has(sender)
				_acks[sender] = String(dict.get("build", dict.get("version", "?")))
				_ack_items[sender] = dict.get("keys", []) if dict.get("keys", []) is Array else []
				if first:
					log_line("%s has Blackout Roulette %s" % [_member_name(sender), _acks[sender]])
				_update_items()
		"items":
			if table.is_host():
				return
			var me := int(table.steam().STEAM_ID)
			_acked_by_host = me in dict.get("acked", []).map(func(i): return int(i))
			_set_mutations(Mutations.clean(dict.get("mutations", [])))
			var on := bool(dict.get("on", false))
			var keys: Array = dict.get("keys", []) if dict.get("keys", []) is Array else []
			if on != items_on or _items_reason == "" or keys != _items_in_play:
				log_line("host says items are %s: %s %s" % ["on" if on else "off", dict.get("reason", ""), keys])
				if on and not keys.is_empty() and (not items_on or keys != _items_in_play):
					hud.show_note(_in_the_briefcase(keys), 6.0)
			items_on = on
			_items_in_play = keys
			_items_reason = String(dict.get("reason", ""))
		"hello":
			if table.is_host():
				return
			_hello_received = true
			_match_known = true
			_refresh_names()
			_match_label = String(dict.get("label", dict.get("preset", "standard")))
			_match_rules = dict.get("rules", {}) if dict.get("rules", {}) is Dictionary else {}
			_match_threshold = float(dict.get("threshold", 0.5))
			_set_mutations(Mutations.clean(dict.get("mutations", [Mutations.LAST_CALL])))
			log_line("host runs Blackout Roulette %s, %s, %s rules" % [dict.get("version", "?"), Mutations.titles(mutations), _match_label])
			_show_banner(_match_label)
		"call":
			if table.is_host():
				return
			_apply_call(dict.get("call", {}))


## Client to host. The host reads it in its packet manager hook like any other packet.
func _send_to_host(alias: String, payload: Dictionary) -> void:
	var packets = table.packets()
	if packets == null:
		return
	var dict := {
		"packet category": PACKET_CATEGORY,
		"packet alias": alias,
		"sent_from": "client",
		"packet_id": -1,
	}
	dict.merge(payload)
	packets.send_p2p_packet(int(table.steam().HOST_ID), dict)


func _broadcast(alias: String, payload: Dictionary) -> void:
	var packets = table.packets()
	if packets == null:
		return
	var dict := {
		"packet category": PACKET_CATEGORY,
		"packet alias": alias,
		"sent_from": "host",
		"packet_id": -1,
	}
	dict.merge(payload)
	packets.send_p2p_packet(0, dict) # does nothing in bot mode (no peers)


# --- Items ---------------------------------------------------------------------------------

## From game/items/item_installer.gd once this machine can show and play these items (keys).
func on_items_installed(keys: Array) -> void:
	items_installed = keys
	items_ready = true
	if table.is_host():
		_update_items()
	else:
		_ack_until_heard()


## Client: tell the host we're here until it confirms (packets can beat the host's scene load).
func _ack_until_heard() -> void:
	for i in 20:
		if _acked_by_host or not table.in_match():
			return
		_send_to_host("ack", {
			"version": VERSION, "build": _build, "keys": items_installed, "steam_id": int(table.steam().STEAM_ID),
		})
		await get_tree().create_timer(1.5).timeout
	if not _acked_by_host:
		log_line("the host never confirmed our ack (it may not have the mod)")


## Host: decide, apply to the item pool, tell everyone.
func _update_items() -> void:
	if not table.is_host() or not table.in_match():
		return
	var members: Array = table.steam().LOBBY_MEMBERS.map(func(m): return int(m.steam_id))
	var bots := bool(table.vars().mp_debugging)
	var everyone: Dictionary = Lobby.decide(Lobby.AUTO, _build, int(table.steam().HOST_ID), members, _acks, bots)
	_everyone_has_mod = everyone.items or settings.items == Lobby.ON
	if not _mutations_settled:
		_set_mutations(Mutations.in_play(settings.mutations, _everyone_has_mod))
	var d := Lobby.decide(settings.items, _build, int(table.steam().HOST_ID), members, _acks, bots)
	if not has_mutation(Mutations.LAST_CALL):
		d.items = false
		d.reason = "they belong to Last Call, which is off"
	var shared: Array = Lobby.shared_items(items_installed, _ack_items)
	var keys: Array = shared.filter(func(k): return not k in settings.disabled_items)
	if args.get("new-items") is String: # testing: --blackout-new-items=round_on_the_house,moonshine
		keys = keys.filter(func(k): return k in String(args["new-items"]).split(","))
	var on: bool = d.items and not keys.is_empty()
	var reason: String = d.reason
	if items_installed.is_empty():
		reason = "the new items didn't install on the host"
	elif shared.is_empty():
		reason = "the new items didn't install for someone"
	elif keys.is_empty():
		reason = "every new item is switched off in settings"
	if on != items_on or reason != _items_reason or keys != _items_in_play:
		log_line("items %s: %s %s" % ["on" if on else "off", reason, keys])
	items_on = on
	_items_in_play = keys if on else []
	_items_reason = reason
	_items_missing = everyone.missing + everyone.mismatched
	var gs = table.game_state()
	if gs != null:
		for r in gs.MAIN_item_resource_array:
			var key := Items.key_of(int(r.id))
			if key != "":
				r.distribution_enabled = key in _items_in_play
				if args.has("new-items"): # testing: lots of them
					r.max_amount_on_table = 2
	_broadcast("items", {"on": on, "reason": reason, "acked": _acks.keys(), "keys": _items_in_play, "mutations": mutations})


var _items_missing: Array = []

## Host, at the first load: say which new items are in, or why there aren't any.
func _note_items_for_host() -> void:
	var left_out: Array = settings.mutations.filter(func(id): return not has_mutation(id))
	if not left_out.is_empty():
		var names: Array = _items_missing.map(func(id): return _member_name(int(id)))
		hud.show_note("%s is off this match: not everyone has the same Blackout Roulette (%s)." % [Mutations.titles(left_out).capitalize(), ", ".join(names)], 10.0)
		return
	if not has_mutation(Mutations.LAST_CALL):
		return
	if items_on:
		hud.show_note(_in_the_briefcase(_items_in_play), 6.0)
		return
	if settings.items == Lobby.OFF:
		return
	var who: Array = _items_missing.map(func(id): return _member_name(int(id)))
	var text := "No new items this match: %s" % _items_reason
	if not who.is_empty():
		text += " (%s)" % ", ".join(who)
	hud.show_note(text + ".", 10.0)


static func _in_the_briefcase(keys: Array) -> String:
	var names: Array = keys.map(func(k): return Items.label_of(k))
	return "New in the briefcase this match: %s." % ", ".join(names)


func _member_name(steam_id: int) -> String:
	for p in table.all_props():
		if int(p.user_id) == steam_id:
			return String(p.user_name)
	return str(steam_id)


# --- Refereeing (host) ---------------------------------------------------------------------

func _refereeing() -> bool:
	return referee != null and table.is_host()


## Host, at the first load: the mutations are final. Tell everyone what's being played.
func _announce_match() -> void:
	_match_open = true
	_match_known = true
	if has_mutation(Mutations.LAST_CALL):
		_start_referee()
	_broadcast("hello", {
		"version": VERSION, "preset": settings.preset, "label": _match_label, "mutations": mutations,
		"rules": _match_rules, "threshold": _match_threshold,
	})
	_show_banner(_match_label)
	_note_items_for_host()


func _start_referee() -> void:
	referee = Referee.new(settings.rules(), settings.brave_blank_threshold, double_barrel())
	referee.set_players(table.sockets())
	_match_rules = referee.config
	_match_threshold = settings.brave_blank_threshold
	_match_label = settings.label()
	log_line("refereeing %d players with %s rules" % [table.sockets().size(), _match_label])


func _host_event(event: Dictionary) -> void:
	referee.set_players(table.sockets())
	var calls: Array[Dictionary] = referee.handle(event)
	log_line("event %s -> %s" % [JSON.stringify(event), str(calls.map(func(c): return c.rule))])
	for call in calls:
		call["delay"] = float(DELAY.get(event.type, 0.5))
		_broadcast("call", {"call": call})
		_apply_call(call)


# --- Presentation (everyone) ---------------------------------------------------------------

func _apply_call(call: Dictionary) -> void:
	if call.is_empty():
		return
	tab.add_call(call)
	var who: Array = call.get("drinks", []).map(func(d): return "%s %s %d" % [table.name_of(int(d.socket)), d.kind, int(d.count)])
	log_line("CALL %s (%s): %s" % [call.rule, String(call.get("detail", "")).replace("{subject}", table.name_of(int(call.get("subject", -1)))), ", ".join(who)])
	var delay := float(call.get("delay", 0.0))
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(func():
			if table.in_match():
				hud.show_call(call))
	else:
		hud.show_call(call)


func _show_banner(preset: String) -> void:
	if mutations.is_empty():
		return
	var lines := ["BLACKOUT ROULETTE"]
	if has_mutation(Mutations.LAST_CALL):
		lines = ["BLACKOUT ROULETTE · %s RULES" % preset.to_upper(), "HOLD TAB FOR THE TAB · F1 FOR THE RULES"]
	if double_barrel():
		lines.append("ONE LIVE, ONE BLANK\nPICK A BARREL WITH THE WHEEL OR Q / E")
	hud.show_call({
		"rule": "banner", "title": Mutations.titles(mutations), "subject": -1, "drinks": [], "handout": {},
		"detail": "\n".join(lines),
	})


func _warn_if_host_unmodded() -> void:
	await get_tree().create_timer(8.0).timeout
	if not _hello_received and table.in_match():
		log_line("no hello from the host: they aren't running Blackout Roulette")
		hud.show_note("The host isn't running Blackout Roulette, so there are no drink calls this match.", 10.0)


func _refresh_names() -> void:
	var names := {}
	for s in table.sockets():
		names[s] = table.name_of(s)
	hud.names = names
	hud.local_socket = table.local_socket()


# --- Match lifecycle -----------------------------------------------------------------------

func _on_lobby_exiting(lobby: Node) -> void:
	if _lobby != lobby: # a newer lobby already took over
		return
	_lobby = null
	rules_menu.close()
	hud.set_hint("")


## Leaving a match any way: nothing of it stays on screen.
func _on_match_exiting() -> void:
	if not _own_match_settings.is_empty():
		table.vars().active_match_customization_dictionary = _own_match_settings
		_own_match_settings = {}
	mutations = []
	_gun = null
	barrel_hud.on_round_over()
	rules_menu.close()
	_table_blocked = false
	hud.clear()
	hud.names = {}


## While the F1 rules are open in a match, the table can't be clicked through them (the game reads
## clicks before any UI does), and the pointer stays visible (the game hides it when it isn't
## your turn). The game's own Esc menu switches off the same raycast.
func _guard_table() -> void:
	var viewing: bool = rules_menu.is_open() and table.in_match()
	if not viewing and not _table_blocked:
		return
	var p = table.props(table.local_socket())
	if p == null:
		return
	if viewing:
		if not _table_blocked or p.mouse_raycast.getting_selection:
			p.mouse_raycast.SetMouseRaycast(false)
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		var game_menu: bool = p.intermediary.ingame_lobby_ui.viewing_ui
		p.mouse_raycast.SetMouseRaycast(not game_menu)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p.cursor.cursor_visible or game_menu else Input.MOUSE_MODE_HIDDEN
	_table_blocked = viewing


## The drink under the pointer, if it's yours to pour out right now, else null.
func _pourable_under_pointer(p) -> Node3D:
	if p == null or not items_on or rules_menu.is_open():
		return null
	if not p.has_turn or not p.major_permission_enabled or p.is_stealing_item or p.is_interacting_with_item or p.is_holding_shotgun:
		return null
	if p.camera_look.looking_active or not p.mouse_raycast.getting_selection:
		return null
	var branch = p.interaction.activeInteractionBranch
	if branch == null or not is_instance_valid(branch) or branch.interactionAlias != "item" or not branch.interactionAllowed:
		return null
	if int(branch.socket_number) != int(p.socket_number) or not Pour.can_pour(int(branch.item_id)):
		return null
	return branch.get_parent()


## X over one of your drinks on your turn. Works on a greyed-out one too (a second Liquid Courage).
func _pour_hovered() -> void:
	if not table.in_match():
		return
	var p = table.props(table.local_socket())
	var item := _pourable_under_pointer(p)
	if item == null:
		return
	get_viewport().set_input_as_handled()
	p.description.EndLerp()
	p.item_interaction.PourRequest(item)
	# If the host refuses (or it gets lost), don't leave the player unable to click anything.
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(p) and p.is_active and p.has_turn and not p.is_interacting_with_item and not p.is_holding_shotgun \
			and is_instance_valid(item) and table.current_turn_socket() == int(p.socket_number):
		p.permissions.SetMainPermission(true)


const POUR_HINT := "\nX: POUR IT OUT"

## Your own drinks say so in their tooltip.
func _label_pourable() -> void:
	if not items_on or not table.in_match():
		return
	var p = table.props(table.local_socket())
	if p == null:
		return
	for item in p.user_inventory_instance_array:
		if item == null or not is_instance_valid(item) or not Pour.can_pour(int(item.get_child(1).item_id)):
			continue
		var indicator = item.get_child(0)
		if not String(indicator.itemDescription).ends_with(POUR_HINT):
			indicator.itemDescription += POUR_HINT


func _in_lobby() -> bool:
	return _lobby != null and is_instance_valid(_lobby) and _lobby.is_inside_tree()


## The way in to the rules: a row in the lobby's own menu, or plain text if there's no room for it.
func _add_lobby_row(lobby: Node) -> void:
	if not is_instance_valid(lobby) or lobby != _lobby:
		return
	var row := LobbyRow.new()
	if not row.join(lobby, func(): rules_menu.open_editor(settings, _lobby)):
		row.free()
		log_line("the lobby's menu changed shape (game update?): F1 hint in the corner instead")
		hud.set_hint("F1  ·  MUTATIONS AND RULES")


func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root:
		return
	if node.scene_file_path.ends_with("mp_lobby.tscn"):
		_lobby = node
		rules_menu.close()
		_add_lobby_row.call_deferred(node)
		# The hint and the editor belong to the lobby: leaving it any way (match, main menu,
		# singleplayer) takes them down.
		node.tree_exiting.connect(_on_lobby_exiting.bind(node), CONNECT_ONE_SHOT)
	elif node.name == "mp_main":
		log_line("multiplayer match scene loaded")
		node.tree_exiting.connect(_on_match_exiting, CONNECT_ONE_SHOT)
		rules_menu.close()
		hud.set_hint("")
		_match_rules = {}
		_match_label = ""
		referee = null
		mutations = []
		_mutations_settled = false
		_everyone_has_mod = false
		_match_known = false
		_shell_show_seconds = -1.0
		_match_open = false
		_gun = null
		barrels = Barrels.new()
		tab.clear()
		hud.clear()
		hud.names = {}
		_hello_received = false
		_loads = 0
		items_installed = []
		items_ready = false
		items_on = false
		_items_in_play = []
		courage.clear()
		_courage_round = -1
		_items_reason = ""
		_items_missing = []
		_acks.clear()
		_ack_items.clear()
		_acked_by_host = false
		_touch()
		var installer := ItemInstaller.new()
		installer.mod = self
		installer.table = table
		node.add_child.call_deferred(installer)
		if args.has("autoplay"):
			var bot := Autoplay.new()
			bot.mod = self
			bot.table = table
			node.add_child.call_deferred(bot)
		if args.has("dump"):
			var dev = load((get_script() as Script).resource_path.get_base_dir().path_join("game/devtools.gd")).new()
			dev.mod = self
			dev.table = table
			node.add_child.call_deferred(dev)


# --- Mutations -------------------------------------------------------------------------------

func has_mutation(id: String) -> bool:
	return id in mutations


func double_barrel() -> bool:
	return Mutations.DOUBLE_BARREL in mutations


func _set_mutations(ids: Array) -> void:
	if ids == mutations:
		return
	mutations = ids
	hud.tab_on = has_mutation(Mutations.LAST_CALL)
	log_line("mutations: %s" % (Mutations.titles(ids) if not ids.is_empty() else "none"))
	var gs = table.game_state()
	if gs != null:
		if _shell_show_seconds < 0.0:
			_shell_show_seconds = gs.MAIN_sequence_visible_duration
		# Always the same two shells: no need to study them. Everyone runs this timer.
		gs.MAIN_sequence_visible_duration = minf(SHELL_SHOW, _shell_show_seconds) if double_barrel() else _shell_show_seconds
	if double_barrel() and _gun == null and table.in_match():
		_gun = DoubleBarrelGun.new()
		_gun.mod = self
		_gun.table = table
		table.intermediary().add_child(_gun)
	elif not double_barrel() and _gun != null:
		_gun.remove()
		_gun = null


## Host, from the round manager hook, before the game rolls a round's charges and items. Before the
## first one, settles which mutations are on: if one needs everyone, waits a moment for the players
## who haven't answered yet (the game starts 2 seconds after the scene loads). Then fills in the
## match settings that suit them, for this match only: the host's own come back when it ends.
func before_round() -> void:
	if _mutations_settled or not table.is_host():
		return
	if settings.mutations.any(func(id): return Mutations.CATALOG[id].everyone):
		var deadline := Time.get_ticks_msec() + WAIT_FOR_PLAYERS_MSEC
		while not _everyone_has_mod and table.in_match() and Time.get_ticks_msec() < deadline:
			await get_tree().create_timer(0.1).timeout
		if not table.in_match():
			return
	if items_ready:
		_update_items()
	else:
		_set_mutations(Mutations.in_play(settings.mutations, _everyone_has_mod))
	_mutations_settled = true
	var custom: Dictionary = table.vars().active_match_customization_dictionary
	if not custom.is_empty():
		_own_match_settings = custom
		table.vars().active_match_customization_dictionary = Mutations.apply_match_settings(custom, mutations, settings.recommended_settings)


## Host, from the round manager hook: the game just made a new load.
func shape_load(game_state) -> void:
	if not table.is_host():
		return
	if not double_barrel():
		return
	var queue := ["live", "blank"]
	if rng.randf() < 0.5:
		queue.reverse()
	var d: Dictionary = game_state.MAIN_active_sequence_dict
	d.sequence = ["live", "blank"]
	d.sequence_visible = ["live", "blank"]
	d.sequence_in_shotgun = queue
	var sent: Dictionary = game_state.MAIN_active_sequence_dict_send
	sent.sequence = d.sequence.duplicate()
	sent.sequence_visible = d.sequence_visible.duplicate()


## Host: the game's own queue of shells.
func _shell_queue() -> Array:
	var gs = table.game_state()
	return gs.MAIN_active_sequence_dict.get("sequence_in_shotgun", []) if gs != null and gs.MAIN_active_sequence_dict is Dictionary else []


## From the shotgun hook, on every machine: the gun is about to go off.
func on_fire(socket: int, barrel: int, lives: int) -> void:
	if _gun != null and barrel >= 0:
		_gun.fired(socket, barrel, lives)


## From the shotgun hook, on every machine: a shell left the gun (the host's queue already lost it).
func on_shell_out(barrel: int, socket: int) -> void:
	if not double_barrel() or barrel < 0:
		return
	barrels.spend(barrel, socket)
	if table.is_host():
		barrels.removed(barrel, _shell_queue())


# --- Hooks ---------------------------------------------------------------------------------

func _install_hooks() -> void:
	var base := (get_script() as Script).resource_path.get_base_dir()
	for target in HOOKS:
		var original = load(target)
		if original == null:
			log_line("HOOK FAILED %s: the game doesn't have this script (game update?)" % target)
			continue
		var hook = load(base.path_join(HOOKS[target]))
		if hook == null or not (hook as GDScript).can_instantiate():
			log_line("HOOK FAILED %s: %s didn't compile (see godot.log)" % [target, HOOKS[target]])
			continue
		hook.take_over_path(target)
		hooks_ok += 1
	log_line("hooks: %d/%d installed" % [hooks_ok, HOOKS.size()])


# --- Bot mode (testing) ---------------------------------------------------------------------

## --blackout-bots: the game's own debug mode. A local match against three bots (RAM, CROM,
## BIT), no Steam lobby. Bots only move when told: with --blackout-autoplay the mod plays every
## seat (yours too, unless --blackout-play); without it use the game's debug keys.
func _start_bots() -> void:
	var gv = get_node("/root/GlobalVariables")
	var gs = get_node("/root/GlobalSteam")
	gv.mp_debugging = true
	gv.mp_debug_keys_enabled = not args.has("play")
	gs.STEAM_ID = 1234
	var custom: Dictionary = gv.debug_match_customization.duplicate(true)
	if args.has("rounds"):
		custom.number_of_rounds = clampi(int(args.rounds), 1, 3)
	custom.skipping_intro = true
	if args.has("charges"):
		for r in custom.get("round_property_array", []):
			r.starting_health = clampi(int(args.charges), 1, 6)
	if args.has("gun"): # testing: only what touches the shotgun
		for r in custom.get("round_property_array", []):
			for ip in r.get("item_properties", []):
				ip.is_ingame = int(ip.item_id) in [1, 2, 5]
			for l in r.get("shell_load_properties", []):
				l.number_of_items = 4
	if args.has("new-items"): # testing: the briefcase only holds our items
		for r in custom.get("round_property_array", []):
			for ip in r.get("item_properties", []):
				ip.is_ingame = false
	gv.active_match_customization_dictionary = custom
	gv.debug_round_index_to_end_game_at = int(custom.number_of_rounds) - 1
	log_line("bot mode: %d round(s)%s" % [custom.number_of_rounds, ", autoplay" if args.has("autoplay") else ""])
	for i in 3:
		await get_tree().process_frame
	get_tree().change_scene_to_file("res://multiplayer/scenes/mp_main.tscn")


## --blackout-rules-menu (testing): screenshot the lobby and the rules menu, opened from its row;
## then (with --blackout-bots) the match view once the host's rules are in.
func _preview_rules_menu() -> void:
	if not args.has("bots"):
		await get_tree().create_timer(4.0).timeout
		get_tree().change_scene_to_file("res://multiplayer/scenes/mp_lobby.tscn")
		await get_tree().create_timer(16.0).timeout
		await hud._screenshot("lobby")
		var row = _lobby.get_node_or_null(LobbyRow.HOME + "/blackout row")
		if row != null:
			await _click(row, "lobby_hover")
		log_line("lobby row there=%s, its click opened the rules=%s" % [row != null, rules_menu.is_open()])
		if not rules_menu.is_open():
			rules_menu.open_editor(settings, _lobby)
		await get_tree().create_timer(0.5).timeout
		await hud._screenshot("rules_editor")
		var next: Array = rules_menu._calls.find_children("*", "Button", true, false).filter(func(b): return b.text == ">")
		if not next.is_empty():
			await _click(next[0], "rules_hover")
		log_line("a click turned the page=%s" % (rules_menu._page == 1))
		await hud._screenshot("rules_page2")
		await _click(rules_menu._return)
		log_line("a click on RETURN closed the rules=%s" % not rules_menu.is_open())
		await hud._screenshot("lobby_after")
		if args.has("quit"):
			get_tree().quit()
		return
	while not _match_known:
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(6.0).timeout
	rules_menu.open_view(_match_rules, _match_threshold, _match_label, _items_in_play, mutations)
	await get_tree().create_timer(0.5).timeout
	await hud._screenshot("rules_view")
	var p = table.props(table.local_socket())
	log_line("rules open: table clickable=%s, pointer visible=%s" % [p.mouse_raycast.getting_selection, Input.mouse_mode == Input.MOUSE_MODE_VISIBLE])
	rules_menu.close()
	await get_tree().create_timer(0.2).timeout
	log_line("rules closed: table clickable=%s" % p.mouse_raycast.getting_selection)
	if args.has("quit") and not args.has("autoplay"):
		get_tree().quit()


## With the mouse, like a player. `shot`: a screenshot while the pointer is on it.
func _click(c: Control, shot := "") -> void:
	var at: Vector2 = get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size / 2))
	for step in [null, true, false]:
		var ev: InputEventMouse = InputEventMouseMotion.new() if step == null else InputEventMouseButton.new()
		ev.position = at
		if step != null:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = step
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.3).timeout
		if step == null and shot != "":
			await hud._screenshot(shot)


# --- Helpers -------------------------------------------------------------------------------

## Testing (--blackout-new-items without screenshots): the slowest frame over a drink.
func _measure_frames(name: String) -> void:
	_worst_frame_ms = 0.0
	var Liquid = load((get_script() as Script).resource_path.get_base_dir().path_join("game/fx/liquid.gd"))
	Liquid.busy_usec = 0
	Liquid.busy_updates = 0
	var liquids := get_tree().root.find_children("liquid", "", true, false).size()
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_msec()
	await get_tree().create_timer(2.3).timeout
	var secs := (Time.get_ticks_msec() - start) / 1000.0
	var n := Engine.get_process_frames() - frames
	log_line("perf %s: %.0f fps, slowest frame %.1f ms; %d liquids, %.3f ms/frame in them, %d updates" % [
		name, n / secs, _worst_frame_ms, liquids, Liquid.busy_usec / 1000.0 / maxi(n, 1), Liquid.busy_updates])


func _process(delta: float) -> void:
	_worst_frame_ms = maxf(_worst_frame_ms, delta * 1000.0)
	_pace.seconds += delta
	_pace_clock += delta
	_guard_table()
	_label_pourable()


## Testing (--blackout-gun with --blackout-screenshots): the shotgun on the table, in hand,
## breaking open and under the magnifying glass.
var _gun_shots := {}
func gun_snapshots(name: String, at: Array) -> void:
	if not (args.has("gun") and args.has("screenshots")) or int(_gun_shots.get(name, 0)) >= 2:
		return
	_gun_shots[name] = int(_gun_shots.get(name, 0)) + 1
	var start := _pace.seconds as float
	for t in at:
		while _pace.seconds - start < float(t):
			await get_tree().process_frame
		hud._screenshot("gun_%s_%.2f" % [name, float(t)])


## Testing (--blackout-new-items or --blackout-pour with --blackout-screenshots): screenshots at the given seconds
## from now, at most a few batches per match.
var _snapshot_batches := 0
var _worst_frame_ms := 0.0
var _pace_clock := 0.0 # game seconds since the recording began
func debug_snapshots(name: String, at: Array) -> void:
	if args.has("new-items") and not args.has("screenshots"):
		_measure_frames(name)
		return
	var wanted: bool = args.has("new-items") or (args.has("pour") and name.begins_with("pour"))
	if not (wanted and args.has("screenshots")) or _snapshot_batches >= 14:
		return
	_snapshot_batches += 1
	var start := Time.get_ticks_msec()
	for t in at:
		await get_tree().create_timer(maxf(float(t) - (Time.get_ticks_msec() - start) / 1000.0, 0.0)).timeout
		hud._screenshot("%s_%.1f" % [name, float(t)])

## Testing (--blackout-record): notes for lining up autoplay's recording with what happened.
func log_debug(what: String, msg: String) -> void:
	if args.has("record"):
		log_line("%s at %.2f: %s" % [what, _pace_clock, msg])


func log_line(msg: String) -> void:
	var line := "[%s] %s" % [Time.get_time_string_from_system(), msg]
	print("[BlackoutRoulette] ", msg)
	if _log != null:
		_log.store_line(line)
		_log.flush()


func _touch() -> void:
	last_activity_msec = Time.get_ticks_msec()


## --blackout-bots --blackout-autoplay --blackout-quit --blackout-rounds=1 --blackout-seed=7
## (after a bare "--" on the command line, or anywhere).
static func _parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if not a.begins_with("--blackout-"):
			continue
		var kv: PackedStringArray = a.trim_prefix("--blackout-").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


static func _to_int(v) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and v.is_valid_int():
		return v.to_int()
	return -1
