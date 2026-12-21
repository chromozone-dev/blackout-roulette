## Hook: lets Blackout Roulette's own packets ride the game's Steam P2P channel, and lets the
## host stamp the Moonshine roll on the game's item packet before it goes out. Everything else
## goes to the game untouched. Unmodded players ignore our packets (unknown category).
extends "res://multiplayer/scripts/MP_PacketManager.gd"


func send_p2p_packet(target: int, packet_data: Dictionary) -> void:
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.stamp_item_packet(packet_data)
	super(target, packet_data)


func PipeData(dict : Dictionary):
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if dict.get("packet category", "") == "BlackoutRoulette":
		if mod != null:
			mod.receive_packet(dict, temp_id)
		return
	if mod != null:
		mod.stamp_item_packet(dict)
	super(dict)
