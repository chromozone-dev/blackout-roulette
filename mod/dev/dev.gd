## Testing, from the command line: bot matches, screenshots, and notes for the log. Does nothing in a
## normal game. The flags are --blackout-<name>[=value], after a bare "--" or anywhere; see
## tools/launch.ps1 and docs/development.md.
extends Node

const Catalog = preload("../catalog.gd")
const Autoplay = preload("autoplay.gd")
const Devtools = preload("devtools.gd")
const LobbyRow = preload("../ui/lobby_row.gd")
const LobbySettings = preload("../ui/lobby_settings.gd")
const Liquid = preload("../sdk/fx/liquid.gd")
const GameItems = preload("../sdk/gun/game_items.gd")

var mod # blackout_roulette.gd
var args: Dictionary
var last_activity_msec := 0
## Game seconds since the match or the recording began.
var clock := 0.0

var _cards_left := 0
var _gun_shots := {}
var _batches := 0
var _worst_frame_ms := 0.0


static func parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if not a.begins_with("--blackout-"):
			continue
		var kv: PackedStringArray = a.trim_prefix("--blackout-").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


func _ready() -> void:
	args = mod.args
	if args.has("background"): # or the game goes fullscreen as it starts (its menu is up next)
		for n in get_tree().root.find_children("*", "", true, false):
			if "defaultOption_windowed" in n:
				n.defaultOption_windowed = true
	if args.has("mutations"): # --blackout-mutations=last_call,double_barrel (not saved)
		mod.settings.mutations = Catalog.clean(Array(String(str(args.mutations)).split(",")))
	if Catalog.MODES.has(str(args.get("mode", ""))): # --blackout-mode=russian_roulette (not saved)
		mod.settings.mode = str(args.mode)
	if args.has("screenshots"):
		_cards_left = 8 if args.screenshots is bool else int(args.screenshots)
		mod.hud.card_shown.connect(_on_card)
	if args.has("seed"):
		mod.rng.seed = hash(str(args.seed))
	if args.has("speed"):
		Engine.time_scale = clampf(float(args.speed), 0.1, 10.0)
	if args.has("rules-menu"):
		_preview_rules_menu()
	if args.has("bots"):
		_start_bots()


func _process(delta: float) -> void:
	clock += delta
	_worst_frame_ms = maxf(_worst_frame_ms, delta * 1000.0)


## Something happened at the table: it hasn't stalled.
func touch() -> void:
	last_activity_msec = Time.get_ticks_msec()


func on_match(scene: Node) -> void:
	touch()
	clock = 0.0
	if args.has("late-mode"): # =russian_roulette: change over once the match is up, as a client does when the host says so
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func(): mod.session.change_mode(str(args["late-mode"])))
	if args.has("menu"): # =20: opens the game's menu (Esc) after so many seconds, and closes it again
		_open_menu(maxf(1.0, float(args.menu)))
	if args.has("autoplay"):
		_add(Autoplay.new(), scene)
	if args.has("dump"):
		_add(Devtools.new(), scene)


## A picture before, under and after it.
func _open_menu(after: float) -> void:
	await get_tree().create_timer(after).timeout
	await screenshot("menu_before")
	mod.table.intermediary().ingame_lobby_ui.ToggleUI()
	await get_tree().create_timer(2.0).timeout
	await screenshot("menu_open")
	mod.table.intermediary().ingame_lobby_ui.ToggleUI()
	await get_tree().create_timer(0.5).timeout
	await screenshot("menu_after")


func _add(tool: Node, scene: Node) -> void:
	tool.mod = mod
	tool.table = mod.table
	scene.add_child.call_deferred(tool)


func on_match_end() -> void:
	if args.has("quit"):
		get_tree().create_timer(14.0).timeout.connect(func():
			mod.log_line("quitting after the match (--blackout-quit)")
			get_tree().quit())


# --- Bot matches --------------------------------------------------------------------------------------------

## --blackout-bots: the game's own debug mode. A local match against three bots (RAM, CROM,
## BIT), no Steam lobby. Bots only move when told: with --blackout-autoplay the mod plays every
## seat (yours too, unless --blackout-play); without it use the game's debug keys. No intro, unless --blackout-intro.
func _start_bots() -> void:
	var gv = get_node("/root/GlobalVariables")
	var gs = get_node("/root/GlobalSteam")
	gv.mp_debugging = true
	gv.mp_debug_keys_enabled = not args.has("play")
	gs.STEAM_ID = 1234
	var custom: Dictionary = gv.debug_match_customization.duplicate(true)
	if args.has("rounds"):
		custom.number_of_rounds = clampi(int(args.rounds), 1, 3)
	custom.skipping_intro = not args.has("intro")
	gv.skipping_intro = custom.skipping_intro # what the game goes by: its lobby copies it over, and there's none here
	for r in custom.get("round_property_array", []):
		if args.has("charges"):
			r.starting_health = clampi(int(args.charges), 1, 6)
		if args.has("gun"): # only what touches the shotgun
			for ip in r.get("item_properties", []):
				ip.is_ingame = int(ip.item_id) in [GameItems.HANDSAW, GameItems.MAGNIFIER, GameItems.BEER]
			for l in r.get("shell_load_properties", []):
				l.number_of_items = 4
		if args.has("new-items"): # the briefcase only holds our items
			for ip in r.get("item_properties", []):
				ip.is_ingame = false
	gv.active_match_customization_dictionary = custom
	gv.debug_round_index_to_end_game_at = int(custom.number_of_rounds) - 1
	mod.log_line("bot mode: %d round(s)%s" % [custom.number_of_rounds, ", autoplay" if args.has("autoplay") else ""])
	for i in 3:
		await get_tree().process_frame
	get_tree().change_scene_to_file("res://multiplayer/scenes/mp_main.tscn")


# --- Screenshots (user://screenshots) --------------------------------------------------------------------------

func screenshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	get_viewport().get_texture().get_image().save_png("user://screenshots/%d_%s.png" % [Time.get_ticks_msec(), name])


func _on_card(id: String) -> void:
	if _cards_left > 0:
		_cards_left -= 1
		screenshot("call_" + id)


func snapshot_tab() -> void:
	if args.has("screenshots"):
		await get_tree().create_timer(0.5).timeout
		screenshot("tab")


## With --blackout-gun: the shotgun on the table, in hand, breaking open and under the magnifying
## glass, at the given game seconds from now. Twice per name.
func gun_snapshots(name: String, at: Array) -> void:
	if not (args.has("gun") and args.has("screenshots")) or int(_gun_shots.get(name, 0)) >= 2:
		return
	_gun_shots[name] = int(_gun_shots.get(name, 0)) + 1
	var start := clock
	for t in at:
		while clock - start < float(t):
			await get_tree().process_frame
		screenshot("gun_%s_%.2f" % [name, float(t)])


func gun_shot_snapshots(p, packet: Dictionary) -> void:
	gun_snapshots("shoot_%s_%s" % ["fp" if p.is_active else "tp", packet.shooter_socket_target_direction],
		[0.7, 1.12, 1.2, 1.4, 2.2, 2.45, 2.55, 2.65, 2.75, 2.85, 2.95, 3.1])


func gun_item_snapshots(p, packet: Dictionary) -> void:
	if int(packet.item_id) in [GameItems.HANDSAW, GameItems.MAGNIFIER, GameItems.BEER]:
		gun_snapshots("item%d_%s" % [int(packet.item_id), "fp" if p.is_active else "tp"], [1.6, 1.95, 2.05, 2.1, 2.15, 2.2, 2.3, 2.7, 3.0])


## An item's act: before it, at its moments, and after.
func act_snapshots(act, p) -> void:
	var at: Array = [0.2] + act.moments().map(func(m): return m + 0.45) + [act.seconds() + 0.65]
	debug_snapshots("%s_%s_%s" % [act.name, "fp" if p.is_active else "tp", p.user_name], at)


func load_snapshots(loads: int) -> void:
	if loads <= 2:
		debug_snapshots("table_load%d" % loads, [0.2])
	gun_snapshots("table", [1.6, 2.0, 2.15, 2.25, 2.35, 2.45, 2.55, 2.65, 2.75, 2.85, 3.0, 3.15, 3.4])


## With --blackout-new-items, --blackout-pour or --blackout-shots=<what their names begin with>: at the given
## seconds from now, a few batches a match.
func debug_snapshots(name: String, at: Array) -> void:
	if args.has("new-items") and not args.has("screenshots"):
		_measure_frames(name)
		return
	var wanted: bool = args.has("new-items") or (args.has("pour") and name.begins_with("pour")) \
		or (args.has("shots") and name.begins_with(str(args.shots)))
	if not (wanted and args.has("screenshots")) or _batches >= 14:
		return
	_batches += 1
	var start := Time.get_ticks_msec()
	for t in at:
		await get_tree().create_timer(maxf(float(t) - (Time.get_ticks_msec() - start) / 1000.0, 0.0)).timeout
		screenshot("%s_%.1f" % [name, float(t)])


# --- Notes for the log --------------------------------------------------------------------------------------------

## With --blackout-new-items and no screenshots: the slowest frame over a drink.
func _measure_frames(name: String) -> void:
	_worst_frame_ms = 0.0
	Liquid.busy_usec = 0
	Liquid.busy_updates = 0
	var liquids := get_tree().root.find_children("liquid", "", true, false).size()
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_msec()
	await get_tree().create_timer(2.3).timeout
	var secs := (Time.get_ticks_msec() - start) / 1000.0
	var n := Engine.get_process_frames() - frames
	mod.log_line("perf %s: %.0f fps, slowest frame %.1f ms; %d liquids, %.3f ms/frame in them, %d updates" % [
		name, n / secs, _worst_frame_ms, liquids, Liquid.busy_usec / 1000.0 / maxi(n, 1), Liquid.busy_updates])


## With --blackout-record: for lining up autoplay's recording with what happened.
func log_debug(what: String, msg: String) -> void:
	if args.has("record"):
		mod.log_line("%s at %.2f: %s" % [what, clock, msg])


# --- The F1 screen ---------------------------------------------------------------------------------------------------

## --blackout-rules-menu: screenshot the lobby and the rules menu, opened from its row; then (with
## --blackout-bots) the match view once the host's rules are in.
func _preview_rules_menu() -> void:
	var menu = mod.rules_menu
	if not args.has("bots"):
		await get_tree().create_timer(4.0).timeout
		get_tree().change_scene_to_file("res://multiplayer/scenes/mp_lobby.tscn")
		await get_tree().create_timer(16.0).timeout
		await screenshot("lobby")
		var row = mod.lobby.get_node_or_null(LobbyRow.HOME + "/blackout row")
		if row != null:
			await _click(row, "lobby_hover")
		mod.log_line("lobby row there=%s, its click opened the rules=%s" % [row != null, menu.is_open()])
		if not menu.is_open():
			mod.edit_rules()
		await get_tree().create_timer(0.5).timeout
		await screenshot("rules_editor")
		var next: Array = menu.right.find_children("*", "Button", true, false).filter(func(b): return b.text == ">")
		if not next.is_empty():
			await _click(next[0], "rules_hover")
		mod.log_line("a click turned the page=%s" % (menu.page_number == 1))
		await screenshot("rules_page2")
		menu.toggle_mutation("double_barrel")
		await screenshot("rules_double")
		menu.step_mode(1)
		await screenshot("rules_next_mode")
		menu.step_mode(-1)
		menu.toggle_mutation("double_barrel")
		await _click(menu.return_button)
		mod.log_line("a click on RETURN closed the rules=%s" % not menu.is_open())
		await screenshot("lobby_after")
		# What it does when you host. There's no lobby on Steam here, so the game keeps it to itself.
		var manager = mod.lobby.get_node(LobbySettings.MANAGER)
		for mutation in ["", "double_barrel"]:
			if mutation != "":
				mod.settings.toggle_mutation(mutation)
			mod.lobby_settings.keep(manager, mod.settings, 4, mod.table.vars())
			manager.lobby_ui.EnterMatchCustomization()
			await get_tree().create_timer(0.3).timeout
			await screenshot("customize%s" % ("" if mutation == "" else "_" + mutation))
			manager.lobby_ui.ExitMatchCustomization()
		if args.has("quit"):
			get_tree().quit()
		return
	while not (mod.in_match() and mod.session.open):
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(6.0).timeout
	menu.open_view(mod.session)
	await get_tree().create_timer(0.5).timeout
	await screenshot("rules_view")
	var p = mod.table.props(mod.table.local_socket())
	mod.log_line("rules open: table clickable=%s, pointer visible=%s" % [p.mouse_raycast.getting_selection, Input.mouse_mode == Input.MOUSE_MODE_VISIBLE])
	menu.close()
	await get_tree().create_timer(0.2).timeout
	mod.log_line("rules closed: table clickable=%s" % p.mouse_raycast.getting_selection)
	if args.has("quit") and not args.has("autoplay"):
		get_tree().quit()


## Every one of these, like a player would.
func click_all(controls: Array) -> void:
	for c in controls:
		await _click(c)


## With the mouse, like a player. `shot`: a screenshot while the pointer is on it.
func _click(c: Control, shot := "") -> void:
	await click_at(c.get_global_transform_with_canvas() * (c.size / 2), shot)


func click_at(point: Vector2, shot := "") -> void:
	var at: Vector2 = get_viewport().get_final_transform() * point
	for step in [null, true, false]:
		var ev: InputEventMouse = InputEventMouseMotion.new() if step == null else InputEventMouseButton.new()
		ev.position = at
		if step != null:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = step
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.3).timeout
		if step == null and shot != "":
			await screenshot(shot)
