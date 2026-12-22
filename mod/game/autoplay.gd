## Test driver for bot mode (--blackout-autoplay): plays every seat, including yours. It grabs
## items, uses some, and shoots random targets, so a whole match runs unattended and the mod's
## calls end up in blackout_roulette.log. It sends the same requests a real player's clicks do,
## through the game's own request functions.
extends Node

const STALL_SECONDS := 90.0
## Items the bots use. Stolen items are limited to ones with no follow-up choice.
const USABLE := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
const STEALABLE := [1, 2, 4, 5, 6, 7, 9, 10, 11, 12]
const OURS := [7, 11, 12] # core/items.gd
const Pour = preload("../core/pour.gd")

var mod # blackout_roulette.gd
var table # table.gd
var rng := RandomNumberGenerator.new()

var _grabbing := {}
var _acting := false


func _ready() -> void:
	rng.seed = int(mod.args.get("seed", Time.get_ticks_usec()))
	mod.log_line("autoplay on (seed %d)" % rng.seed)


func _process(_delta: float) -> void:
	if not table.in_match():
		return
	if mod.args.has("pour") and table.current_turn_socket() < 0 and table.game_state() != null:
		table.game_state().MAIN_active_first_socket_to_die = table.local_socket() # testing: you go first
	if Time.get_ticks_msec() - mod.last_activity_msec > STALL_SECONDS * 1000.0:
		mod.log_line("AUTOPLAY STALLED: nothing happened for %d s" % STALL_SECONDS)
		mod.last_activity_msec = Time.get_ticks_msec()
		if mod.args.has("quit"):
			get_tree().quit(2)
		return
	for p in table.all_props():
		var s := int(p.socket_number)
		if p.is_grabbing_items and int(p.health_current) > 0 and not _grabbing.get(s, false):
			_grab_step(p)
	if _acting:
		return
	var tp = table.props(table.current_turn_socket())
	if tp != null and tp.has_turn and not tp.is_grabbing_items and not tp.is_interacting_with_item:
		_take_turn(tp)


func _grab_step(p) -> void:
	var s := int(p.socket_number)
	_grabbing[s] = true
	if p.is_holding_item_to_place:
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
	if rng.randf() < (0.9 if mod.args.has("pour") else 0.5) and await _use_item(p):
		await _settle(p, 7.0)
	else:
		await _shoot(p)
		await _settle(p, 9.0)
	_acting = false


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
		var ours := choices.filter(func(n): return int(n.get_child(1).item_id) in OURS)
		if not ours.is_empty():
			choices = ours
	var node = choices[rng.randi_range(0, choices.size() - 1)]
	var id := int(node.get_child(1).item_id)
	if mod.items_on and Pour.can_pour(id) and rng.randf() < (0.7 if mod.args.has("pour") else 0.12):
		if mod.args.has("pour") and p.is_active:
			await _pour_like_a_player(p, node)
		else:
			p.item_interaction.PourRequest(node)
		return true
	mod.log_line("autoplay: %s uses item %d" % [table.name_of(s), id])
	p.item_interaction.InteractWithItemRequest(node)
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
	return true


## Testing: your seat does it for real: the pointer on the item, its tooltip, then the X key.
func _pour_like_a_player(p, node: Node3D) -> void:
	p.mouse_raycast.GetRaycastOverride(p.mouse_raycast.unproject_position(node.global_position + Vector3(0, 0.6, 0)))
	await get_tree().create_timer(0.8).timeout
	mod.log_line("autoplay: %s points at item %d; X would pour: %s" % [p.user_name, int(node.get_child(1).item_id), mod._pourable_under_pointer(p)])
	mod.hud._screenshot("pour_tooltip")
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
		10: return table.sockets().size() > 2
		11: return not mod.courage.has(s)
	return true


func _shoot(p) -> void:
	var s := int(p.socket_number)
	var alive := []
	for q in table.all_props():
		if int(q.health_current) > 0:
			alive.append(int(q.socket_number))
	var self_chance := 0.9 if mod.courage.has(s) else 0.4 # brave bots test Liquid Courage
	var target := s if rng.randf() < self_chance else int(alive[rng.randi_range(0, alive.size() - 1)])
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
	p.shotgun.Shoot(null, target)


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
			if node != null and is_instance_valid(node) and int(node.get_child(1).item_id) in STEALABLE:
				return node
	return null


func _free_slot(s: int) -> int:
	var inv = table.game_state().MAIN_inventory_by_socket[s]
	for i in range(inv.size()):
		if inv[i] == {} or inv[i] == null:
			return i
	return -1
