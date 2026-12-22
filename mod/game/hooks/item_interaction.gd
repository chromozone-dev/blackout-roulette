## Hook: reports item use before the game applies it, so health and turn order are still the
## "before" values. The packet reaches every player instance; only the user's one reports.
## Also plays our items (core/items.gd), which the game has no code for.
extends "res://multiplayer/scripts/user scripts/MP_ItemInteraction.gd"

const Items = preload("../../core/items.gd")
const Moonshine = preload("../../core/moonshine.gd")
const Pour = preload("../../core/pour.gd")
const Barrels = preload("../../core/barrels.gd")

## Into the use animation: when the charges show (the drink comes down) and when the beer's
## sound is cut, before its shotgun rack (only if an item's own sound didn't load).
const EFFECT_AT := 1.4
const SOUND_UNTIL := 1.95


func ReceivePacket_InteractWithItem(packet : Dictionary):
	if packet.socket_number == properties.socket_number:
		var mod = get_node_or_null("/root/BlackoutRoulette")
		if mod != null:
			if Pour.is_pour(packet):
				mod.report_pour(int(packet.socket_number), int(packet.item_id))
			else:
				mod.report_item(properties, packet)
				if int(packet.item_id) in [1, 2, 5]:
					mod.gun_snapshots("item%d_%s" % [int(packet.item_id), "fp" if properties.is_active else "tp"], [1.6, 1.95, 2.05, 2.1, 2.15, 2.2, 2.3, 2.7, 3.0])
	super(packet)


func ReceivePacket_InteractWithItem_Secondary(packet : Dictionary):
	if packet.socket_number == properties.socket_number and int(packet.item_id) == 3:
		var mod = get_node_or_null("/root/BlackoutRoulette")
		if mod != null:
			mod.report_jam(int(packet.socket_number), int(packet.item_selected_socket_number))
	super(packet)


func ChangeGameStateWithItem(item_id : int, packet : Dictionary = {}):
	if Pour.is_pour(packet):
		_pour_out(active_id)
		return
	if Items.is_ours(active_id):
		properties.stat_number_of_items_used += 1
		_drink(active_id, packet)
		return
	shotgun.barrel_out = Barrels.of(packet) # a beer racks this one
	await super(item_id, packet)


## Asks the host to pour one of our own drinks out (core/pour.gd): the game's item request, marked.
func PourRequest(item_object_parent : Node3D) -> void:
	properties.permissions.SetMainPermission(false)
	GetItemVariables(item_object_parent)
	var packet = {
		"packet category": "MP_PacketVerification",
		"packet alias": "interact with item request",
		"sent_from": "client",
		"packet_id": 22,
		"item_socket_number": active_interaction_branch.socket_number,
		"local_grid_index": active_interaction_branch.local_grid_index,
		"item_id": active_id,
		"stealing_item": false,
		"sent_from_socket": properties.socket_number,
		Pour.PACKET_KEY: true,
	}
	properties.intermediary.packets.send_p2p_packet_directly_to_host(GlobalSteam.STEAM_ID, packet)
	if GlobalVariables.mp_debugging:
		properties.intermediary.packets.PipeData(packet)


## Runs on every machine. No effect to apply: the game takes the item off the table and picks it
## up as usual, then plays "use item id <active_id>", so point that at the pour animation once the
## pickup (which needs the real id) has started.
func _pour_out(id: int) -> void:
	await get_tree().process_frame
	active_id = Pour.ANIM_BASE + id
	var mod = get_node_or_null("/root/BlackoutRoulette")
	var first_person: bool = properties.is_active
	var animator: AnimationPlayer = animator_items_firstperson if first_person else animator_items_thirdperson
	var anim := ("use item id %d first person" if first_person else "use item id %d third person") % active_id
	var waited := 0.0
	while animator.current_animation != anim and waited < 4.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if mod == null:
		return
	mod.debug_snapshots("pour%d_%s_%s" % [id, "fp" if first_person else "tp", properties.user_name], range(12).map(func(i): return i * 0.2))
	var speaker = properties.item_manager.speaker_fp_initial_interaction if first_person else properties.item_manager.speaker_tp_initial_interaction
	speaker.stream = mod.pour_sounds.get(id)
	if speaker.stream != null:
		speaker.play()


## Runs on every machine for the drinker's instance, so every player ends up in the same state.
func _drink(id: int, packet: Dictionary) -> void:
	var mod = get_node_or_null("/root/BlackoutRoulette")
	var delta := 0
	if id == Items.MOONSHINE:
		delta = Moonshine.delta_of(packet) # the host rolled it (core/moonshine.gd)
	elif id == Items.ROUND_ON_THE_HOUSE:
		delta = Items.house_heal(int(properties.health_current), int(properties.health_on_round_start))
	elif id == Items.LIQUID_COURAGE and mod != null:
		# Right away, not when the drink lands: the host must know before the next shot.
		mod.courage.drink(int(properties.socket_number))
	# The charges change now and show when the drink lands, like the game's cigarettes: two items
	# arriving together after a network hiccup must still add up the same on every machine.
	if delta != 0:
		properties.health_current = maxi(int(properties.health_current) + delta, 1)
	var first_person: bool = properties.is_active
	var animator: AnimationPlayer = animator_items_firstperson if first_person else animator_items_thirdperson
	var anim := ("use item id %d first person" if first_person else "use item id %d third person") % id
	var waited := 0.0
	while animator.current_animation != anim and waited < 4.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if mod != null:
		mod.debug_snapshots("%s_%s" % [Items.key_of(id), properties.user_name], range(23).map(func(i): return i * 0.1))
	await get_tree().create_timer(EFFECT_AT, false).timeout
	if delta != 0:
		if delta > 0:
			properties.health_counter.healing_health = true
		properties.health_counter.UpdateDisplay()
	await get_tree().create_timer(SOUND_UNTIL - EFFECT_AT, false).timeout
	var speaker = properties.item_manager.speaker_fp_initial_interaction if first_person else properties.item_manager.speaker_tp_initial_interaction
	if not speaker.stream is AudioStreamWAV: # ours are; the beer's is an Ogg
		speaker.stop()
