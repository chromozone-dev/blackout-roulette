## Getting rid of one of your own items on your turn without using it. It does nothing else: no shell
## racked, no charges, no turn lost.
##
## It rides on the game's own "interact with item" packets, so the host checks it like any item
## and everyone's game takes the item off the table. The player marks the request; the host marks
## the packet it sends out for it. A game without this mod would play it as using the item, so only
## offer it when everyone has the mod (gun_adapter.gd: discardable()).
extends RefCounted

const PACKET_KEY := "blackout_discard"

## Host: the request being answered right now ({} = none).
var _answering := {}


static func is_discard(packet: Dictionary) -> bool:
	return bool(packet.get(PACKET_KEY, false))


static func is_request(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "interact with item request" and is_discard(packet)


## Only your own items, only `allowed` ids, and never as part of a theft.
static func is_valid_request(packet: Dictionary, allowed: Array) -> bool:
	return (is_request(packet) and int(packet.get("item_id", -1)) in allowed
		and not bool(packet.get("stealing_item", false))
		and int(packet.get("item_socket_number", -1)) == int(packet.get("sent_from_socket", -2)))


## Host: from here until end(), the game answers `request` with an "interact with item" packet.
## False: refuse it.
func begin(request: Dictionary, allowed: Array) -> bool:
	if not is_valid_request(request, allowed):
		return false
	_answering = request
	return true


func end() -> void:
	_answering = {}


## Host: marks the answer to the request. True if it did.
func stamp(packet: Dictionary) -> bool:
	if _answering.is_empty() or packet.has(PACKET_KEY) or String(packet.get("packet alias", "")) != "interact with item":
		return false
	if (int(packet.get("socket_number", -1)) != int(_answering.sent_from_socket)
			or int(packet.get("local_grid_index", -1)) != int(_answering.local_grid_index)
			or int(packet.get("item_id", -1)) != int(_answering.item_id)):
		return false
	packet[PACKET_KEY] = true
	return true
