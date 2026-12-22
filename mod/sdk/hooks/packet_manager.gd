## Hook: lets our own packets ride the game's Steam P2P channel, and lets the gamemode and its
## mutations mark the game's packets: a player's choice on a request, the host's decision on the
## answer. Players without the mod ignore ours (unknown category) and the extra keys.
extends "res://multiplayer/scripts/MP_PacketManager.gd"

const Bridge = preload("bridge.gd")
const Session = preload("../session.gd")


func send_p2p_packet(target: int, packet_data: Dictionary) -> void:
	var mode = Bridge.mode(self)
	if mode != null:
		mode.stamp(packet_data)
	super(target, packet_data)


func send_p2p_packet_directly_to_host(sending_from_id : int, packet_data : Dictionary):
	var mode = Bridge.mode(self)
	if mode != null:
		mode.mark_request(packet_data)
	super(sending_from_id, packet_data)


func PipeData(dict : Dictionary):
	var session = Bridge.session(self)
	if dict.get("packet category", "") == Session.PACKET_CATEGORY:
		if session != null:
			session.receive(dict, temp_id)
		return
	if session == null:
		super(dict)
		return
	session.mode.stamp(dict)
	if not session.mode.begin_request(dict): # refused
		return
	super(dict) # a request is answered in here, so the answer is marked too
	if is_instance_valid(session):
		session.mode.end_request(dict)
