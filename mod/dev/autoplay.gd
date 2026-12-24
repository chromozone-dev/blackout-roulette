## Test driver for bot mode (--blackout-autoplay): plays every seat, including yours. It grabs
## items, uses some, and shoots random targets, so a whole match runs unattended and the mod's
## calls end up in blackout_roulette.log. It sends the same requests a real player's clicks do,
## through the game's own request functions. With --blackout-play your seat is left to you.
extends Node

const STALL_SECONDS := 90.0
## Items the bots use. Stolen items are limited to ones with no follow-up choice of the game's own.
const USABLE := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]
const STEALABLE := [1, 2, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const TOE_TAG := 17
const ASKS := [TOE_TAG, 18, 20] # who it's for
const Items = preload("../mutations/last_call/bar/items.gd")
const Barrels = preload("../mutations/double_barrel/buckshot/barrels.gd")
const Heads = preload("../sdk/heads.gd")

var mod # blackout_roulette.gd
var table # table.gd
var rng := RandomNumberGenerator.new()

var _grabbing := {}
var _acting := false
var _next_look := {} # seat -> when (msec)


func _ready() -> void:
	rng.seed = int(mod.args.get("seed", Time.get_ticks_usec()))
	mod.log_line("autoplay on (seed %d)" % rng.seed)
	if mod.args.has("record"):
		_record()
	if mod.args.has("gun"):
		_gun_step = (int(mod.args.get("seed", 1)) - 1) * 4


## Testing (--blackout-record): the table's sounds, saved over and over to user://record.wav. Test
## runs are silent, so this is how to check what they'd sound like.
func _record() -> void:
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("interactions"), tape)
	tape.set_recording_active(true)
	mod.dev.clock = 0.0
	while true:
		await get_tree().create_timer(4.0).timeout
		tape.get_recording().save_to_wav("user://record.wav")


func _process(_delta: float) -> void:
	if not table.in_match():
		return
	_look_around()
	if (mod.args.has("pour") or mod.args.has("gun") or mod.args.has("me-first")) and mod.session.mode.loads == 0 and table.game_state() != null:
		table.game_state().MAIN_active_first_socket_to_die = table.local_socket() # testing: you go first
	if not mod.args.has("play") and Time.get_ticks_msec() - mod.dev.last_activity_msec > STALL_SECONDS * 1000.0:
		mod.log_line("AUTOPLAY STALLED: nothing happened for %d s" % STALL_SECONDS)
		mod.dev.last_activity_msec = Time.get_ticks_msec()
		if mod.args.has("quit"):
			get_tree().quit(2)
		return
	for p in table.all_props():
		var s := int(p.socket_number)
		if not _yours(p) and p.is_grabbing_items and int(p.health_current) > 0 and not _grabbing.get(s, false):
			_grab_step(p)
	if _acting:
		return
	var turn: int = mod.session.mode.bot_turn()
	var player = table.props(turn)
	if player != null:
		if not _yours(player):
			_take_own_turn(turn)
		return
	if turn == mod.session.mode.NOBODYS_TURN:
		return
	var tp = table.props(table.current_turn_socket())
	if tp != null and not _yours(tp) and tp.has_turn and not tp.is_grabbing_items and not tp.is_interacting_with_item:
		_take_turn(tp)


## Like people do: at whoever's turn it is, at each other, at the table.
func _look_around() -> void:
	var now := Time.get_ticks_msec()
	var turn: int = mod.session.mode.bot_turn()
	if turn < 0:
		turn = table.current_turn_socket()
	var everyone: Array = table.all_props()
	for p in everyone:
		var s := int(p.socket_number)
		if p.is_active or now < _next_look.get(s, 0) or (s == turn and _acting):
			continue
		_next_look[s] = now + randi_range(900, 3200)
		var at = table.props(turn) if randf() < 0.55 else everyone.pick_random()
		var there := Vector3(randf_range(2.0, 7.0), Heads.TABLE_TOP, randf_range(-3.0, 3.0)) if at == null or at == p else Heads.head_of(at, p)
		mod.session.heads.put(s, Heads.direction(there))


## Last Call's drinks and Double Barrel's choice, to play them like a player would.
func bar():
	var m = mod.session.mutation("last_call")
	return m.adapter if m != null else null


func barrels():
	return mod.session.mutation("double_barrel").adapter.barrels


func _yours(p) -> bool:
	return mod.args.has("play") and p.is_active


func _grab_step(p) -> void:
	var s := int(p.socket_number)
	_grabbing[s] = true
	if p.is_holding_item_to_place:
		if mod.args.get("shots", "") == "grab" and not p.is_active: # their hands, on the way from the briefcase to the table
			mod.dev.debug_snapshots("grab_%s" % p.user_name, [0.0, 0.2, 0.4])
		var idx := _free_slot(s)
		if idx >= 0:
			p.item_manager.PlaceItemRequest(idx)
	else:
		p.item_manager.GrabItemRequest()
	await get_tree().create_timer(rng.randf_range(0.9, 1.6)).timeout
	_grabbing[s] = false


func _take_turn(p) -> void:
	_acting = true
	var s := int(p.socket_number)
	await get_tree().create_timer(rng.randf_range(0.6, 1.4)).timeout
	if table.current_turn_socket() != s or not p.has_turn:
		_acting = false
		return
	if mod.args.has("gun") and mod.session.has("double_barrel"):
		await _show_the_gun(p)
		_acting = false
		return
	var keen := 0.8 if mod.args.has("pour") or mod.args.has("gun") else 0.5
	if mod.args.has("me-first") and p.is_active: # for a look at what they have
		keen = 1.0
	if rng.randf() < keen and await _use_item(p):
		await _settle(p, 7.0)
	else:
		await _shoot(p)
		await _settle(p, 9.0)
	_acting = false


## The gamemode has turns of its own.
func _take_own_turn(socket: int) -> void:
	_acting = true
	await get_tree().create_timer(rng.randf_range(1.0, 2.4)).timeout
	var mode = mod.session.mode if table.in_match() else null
	if mode != null and mode.bot_turn() == socket:
		var p = table.props(socket)
		var own: Dictionary = mode.bot_item(socket, rng)
		if not own.is_empty():
			await _use_own(p, own)
			await _settle(p, 12.0)
		elif rng.randf() < 0.3 and await _use_item(p):
			await _settle(p, 12.0)
		else:
			await mode.play_bot(socket, rng)
	_acting = false


## `own`: {item, target}. Your seat clicks on it, like a player.
func _use_own(p, own: Dictionary) -> void:
	for node in p.user_inventory_instance_array:
		if node == null or not is_instance_valid(node) or int(node.get_child(1).item_id) != own.item:
			continue
		mod.log_line("autoplay: %s uses item %d%s" % [p.user_name, own.item, " on %s" % table.name_of(own.target) if own.target != int(p.socket_number) else ""])
		if p.is_active:
			mod.dev.debug_snapshots("own_item", [0.4])
			await mod.dev.click_at(p.cam.cam.unproject_position(node.global_position))
			if p.is_interacting_with_item:
				break
			mod.log_line("FAILED: clicking on item %d did nothing" % own.item)
		p.item_interaction.InteractWithItemRequest(node)
		break
	if own.item in ASKS:
		await _pick(p, own.target)


func _use_item(p) -> bool:
	var s := int(p.socket_number)
	var choices := []
	for node in p.user_inventory_instance_array:
		if node == null or not is_instance_valid(node):
			continue
		var id := int(node.get_child(1).item_id)
		if id in USABLE and _item_makes_sense(s, id):
			choices.append(node)
	if choices.is_empty():
		return false
	if mod.args.has("new-items"): # testing: use ours whenever there are some
		var ours := choices.filter(func(n): return int(n.get_child(1).item_id) in [Items.MOONSHINE, Items.LIQUID_COURAGE, Items.ROUND_ON_THE_HOUSE] + mod.session.mode.own_items())
		if not ours.is_empty():
			choices = ours
	var node = choices[rng.randi_range(0, choices.size() - 1)]
	var id := int(node.get_child(1).item_id)
	if bar() != null and id in bar().discardable() and rng.randf() < (0.7 if mod.args.has("pour") else 0.12):
		if mod.args.has("pour") and p.is_active:
			await _pour_like_a_player(p, node)
		else:
			p.item_interaction.DiscardRequest(node)
		return true
	_pick_barrel(s, false)
	mod.log_line("autoplay: %s uses item %d" % [table.name_of(s), id])
	p.item_interaction.InteractWithItemRequest(node)
	var used := id
	if id == 3:
		await get_tree().create_timer(2.5).timeout
		var target := _random_other(s)
		p.item_interaction.InteractWIthItemRequest_Secondary({"item_id": 3, "item_selected_socket_number": target})
	elif id == 8:
		await get_tree().create_timer(2.5).timeout
		var loot = _stealable_from_others(s)
		if loot != null:
			mod.log_line("autoplay: %s steals item %d" % [table.name_of(s), int(loot.get_child(1).item_id)])
			p.item_interaction.InteractWithItemRequest(loot, true)
			used = int(loot.get_child(1).item_id)
	if used in ASKS:
		await _pick(p, _random_other(s))
	return true


## It asks who it's for. Bots tell the host; your seat clicks on one of the others, like a player.
func _pick(p, target: int) -> void:
	var s := int(p.socket_number)
	var waited := 0.0
	while mod.session.mode.picking() != s and waited < 4.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	if mod.session.mode.picking() != s:
		return
	await get_tree().create_timer(rng.randf_range(2.2, 3.6)).timeout
	if p.is_active:
		while mod.session.mode.picker == null and mod.session.mode.picking() == s:
			await get_tree().create_timer(0.2).timeout
		await get_tree().create_timer(1.0).timeout # the camera's there
		var q = table.props(target)
		mod.log_line("autoplay: %s clicks on %s" % [p.user_name, q.user_name])
		mod.dev.debug_snapshots("pick", [0.4])
		await mod.dev.click_at(p.cam.cam.unproject_position(q.hover_pan.mesh_instance.global_position))
		if mod.session.mode.picking() != s:
			return
		mod.log_line("FAILED: clicking on %s did nothing" % q.user_name)
	mod.session.mode.pick(s, target)


## Testing (--blackout-gun): only your seat plays, working through GUN_STEPS so the screenshots show
## the shotgun from your side (seed 2 starts halfway): [item, barrel] or ["shoot", direction, barrel].
const GUN_STEPS := [
	[1, 0], ["shoot", "right", 2], [2, 0], ["shoot", "forward", 1], [2, 1], ["shoot", "self", 0], [5, 1], ["shoot", "left", 0],
]
var _gun_step := 0

func _show_the_gun(p) -> void:
	var s := int(p.socket_number)
	if not p.is_active:
		p.has_turn = false
		table.intermediary().roundManager.MainRoutine_PassTurn(table.local_socket())
		await get_tree().create_timer(1.5).timeout
		return
	var step: Array = GUN_STEPS[_gun_step % GUN_STEPS.size()]
	_gun_step += 1
	barrels().selected = step[-1]
	barrels().select(0, s, true)
	if step[0] is int:
		for node in p.user_inventory_instance_array:
			if node != null and is_instance_valid(node) and int(node.get_child(1).item_id) == step[0] and _item_makes_sense(s, step[0]):
				mod.log_line("autoplay: item %d, %s barrel" % [step[0], Barrels.NAMES[barrels().selected]])
				p.item_interaction.InteractWithItemRequest(node)
				await _settle(p, 7.0)
				return
		return
	var target := s
	for q in table.all_props():
		if p.shotgun.GetDirection(s, int(q.socket_number)) == step[1]:
			target = int(q.socket_number)
	mod.log_line("autoplay: shoots %s, %s barrel" % [step[1], Barrels.NAMES[barrels().selected]])
	p.shotgun.PickupShotgun()
	mod.dev.gun_snapshots("pick_up", [1.4, 3.0])
	await get_tree().create_timer(3.5).timeout
	p.shotgun.look_manager.LookAtDirection(step[1])
	barrels().selected = step[-1]
	mod.dev.gun_snapshots("aim_" + step[1], [0.6])
	await get_tree().create_timer(0.8).timeout
	p.shotgun.Shoot(null, target)
	await _settle(p, 9.0)


## Testing: your seat does it for real: the pointer on the item, its tooltip, then the X key.
func _pour_like_a_player(p, node: Node3D) -> void:
	p.mouse_raycast.GetRaycastOverride(p.mouse_raycast.unproject_position(node.global_position + Vector3(0, 0.6, 0)))
	await get_tree().create_timer(0.8).timeout
	mod.log_line("autoplay: %s points at item %d; X would pour: %s" % [p.user_name, int(node.get_child(1).item_id), bar().pourable_under_pointer(p)])
	mod.dev.screenshot("pour_tooltip")
	await get_tree().create_timer(0.2).timeout
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_X
		key.pressed = pressed
		Input.parse_input_event(key)
	await get_tree().create_timer(0.2).timeout
	p.mouse_raycast.StopRaycastOverride()


func _item_makes_sense(s: int, id: int) -> bool:
	var gs = table.game_state()
	match id:
		1: return not gs.MAIN_barrel_sawed_off
		3: return _random_other(s) >= 0
		8: return _stealable_from_others(s) != null
		9: return _would_invert(s)
		10: return table.sockets().size() > 2
		11: return not _brave(s)
		14: return mod.session.mode.shell_queue().size() > 1
		TOE_TAG: return table.all_props().filter(func(q): return int(q.health_current) > 0).size() > 2
	var invalid := []
	invalid.resize(id + 1)
	invalid.fill(false)
	mod.session.mode.rule_out(s, invalid)
	return not invalid[id]


## If it can only be yourself you shoot, you don't turn a likely blank into a live.
func _would_invert(s: int) -> bool:
	var shells: Array = mod.session.mode.shell_queue()
	return mod.session.mode.targets(s, table.sockets()) != [s] or shells.count("live") * 2 > shells.size()


func _brave(s: int) -> bool:
	return bar() != null and bar().courage.has(s)


func _shoot(p) -> void:
	var s := int(p.socket_number)
	var alive := []
	for q in table.all_props():
		if int(q.health_current) > 0:
			alive.append(int(q.socket_number))
	alive = mod.session.mode.targets(s, alive)
	var self_chance := 0.9 if _brave(s) else 0.4 # brave bots test Liquid Courage
	var target := s if s in alive and rng.randf() < self_chance else int(alive[rng.randi_range(0, alive.size() - 1)])
	mod.log_line("autoplay: %s shoots %s" % [table.name_of(s), table.name_of(target)])
	table.packets().PipeData({
		"packet category": "MP_PacketVerification",
		"packet alias": "pickup shotgun request",
		"sent_from": "client",
		"packet_id": 10,
		"sent_from_socket": s,
	})
	await get_tree().create_timer(4.0).timeout
	p.shotgun.look_manager.LookAtDirection(p.shotgun.GetDirection(s, target))
	await get_tree().create_timer(0.1).timeout
	_pick_barrel(s, true, target)
	p.shotgun.Shoot(null, target)


## Double Barrel: bots pick at random, and now and then fire both at someone.
func _pick_barrel(s: int, holding_gun: bool, target := -1) -> void:
	if not mod.session.has("double_barrel"):
		return
	var c: Array = barrels().choices(s, false)
	if c.is_empty():
		return
	barrels().selected = c[rng.randi_range(0, c.size() - 1)]
	if holding_gun and target != s and barrels().can_fire_both(s) and rng.randf() < float(mod.args.get("both", 0.2)):
		barrels().selected = Barrels.BOTH


## Wait for the action to play out: until it's someone else's turn or this player can act again.
func _settle(p, max_seconds: float) -> void:
	var s := int(p.socket_number)
	var t := 0.0
	await get_tree().create_timer(2.0).timeout
	while t < max_seconds:
		if table.current_turn_socket() != s or p.is_grabbing_items:
			return
		if p.has_turn and not p.is_interacting_with_item:
			return
		await get_tree().create_timer(0.5).timeout
		t += 0.5


func _random_other(s: int) -> int:
	var others := []
	for q in table.all_props():
		if int(q.socket_number) != s and int(q.health_current) > 0 and not q.is_jammed:
			others.append(int(q.socket_number))
	return -1 if others.is_empty() else int(others[rng.randi_range(0, others.size() - 1)])


func _stealable_from_others(s: int):
	for q in table.all_props():
		if int(q.socket_number) == s:
			continue
		for node in q.user_inventory_instance_array:
			if node != null and is_instance_valid(node) and int(node.get_child(1).item_id) in STEALABLE \
					and int(node.get_child(1).item_id) != 8 and _item_makes_sense(s, int(node.get_child(1).item_id)):
				return node
	return null


func _free_slot(s: int) -> int:
	var inv = table.game_state().MAIN_inventory_by_socket[s]
	for i in range(inv.size()):
		if inv[i] == {} or inv[i] == null:
			return i
	return -1
