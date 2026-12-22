## Hook: reports item use before the game applies it, and hands over the items the game has no code
## for. The packet reaches every player instance; only the user's one reports.
extends "res://multiplayer/scripts/user scripts/MP_ItemInteraction.gd"

const Bridge = preload("bridge.gd")
const Discard = preload("../gun/discard.gd")
const GameItems = preload("../gun/game_items.gd")


func ReceivePacket_InteractWithItem(packet : Dictionary):
	var gun = Bridge.gun(self)
	if gun != null and packet.socket_number == properties.socket_number:
		gun.item_used(properties, packet)
		gun.session.dev.gun_item_snapshots(properties, packet)
	super(packet)


func ReceivePacket_InteractWithItem_Secondary(packet : Dictionary):
	var gun = Bridge.gun(self)
	if gun != null and packet.socket_number == properties.socket_number and int(packet.item_id) == GameItems.JAMMER:
		gun.player_jammed(int(packet.socket_number), int(packet.item_selected_socket_number))
	super(packet)


func ChangeGameStateWithItem(item_id : int, packet : Dictionary = {}):
	var gun = Bridge.gun(self)
	if gun != null and gun.play_item(self, active_id, packet):
		if not Discard.is_discard(packet):
			properties.stat_number_of_items_used += 1
		return
	shotgun.shell_cause = packet # if it takes a shell out
	await super(item_id, packet)


## Asks the host to get rid of one of our own items (sdk/gun/discard.gd): the game's item request, marked.
func DiscardRequest(item_object_parent : Node3D) -> void:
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
		Discard.PACKET_KEY: true,
	}
	properties.intermediary.packets.send_p2p_packet_directly_to_host(GlobalSteam.STEAM_ID, packet)
	if GlobalVariables.mp_debugging:
		properties.intermediary.packets.PipeData(packet)
