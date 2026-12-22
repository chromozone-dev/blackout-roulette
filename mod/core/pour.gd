## Pouring a drink out: on your turn you can get rid of one of your own drinks (the beer and our
## items) without drinking it. It does nothing else: no shell racked, no charges, no turn lost.
##
## It rides on the game's own "interact with item" packets, so the host checks it like any item
## and everyone's game takes the item off the table. The player marks the request; the host marks
## the packet it sends out for it. Only while the new items are on: a game without this mod
## would play it as drinking.
extends RefCounted

const Items = preload("items.gd")

const PACKET_KEY := "blackout_pour"
const BEER := 5
const POURABLE := [BEER, Items.MOONSHINE, Items.LIQUID_COURAGE, Items.ROUND_ON_THE_HOUSE]
## The pour animations are "use item id <this + item id> first/third person".
const ANIM_BASE := 100

## Host: the request being answered right now ({} = none).
var _answering := {}


static func can_pour(id: int) -> bool:
	return id in POURABLE


static func is_pour(packet: Dictionary) -> bool:
	return bool(packet.get(PACKET_KEY, false))


static func is_request(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "interact with item request" and is_pour(packet)


## Only your own drinks, and never as part of a theft.
static func is_valid_request(packet: Dictionary) -> bool:
	return (is_request(packet) and can_pour(int(packet.get("item_id", -1)))
		and not bool(packet.get("stealing_item", false))
		and int(packet.get("item_socket_number", -1)) == int(packet.get("sent_from_socket", -2)))


## Host: between these two, the game answers `request` with an "interact with item" packet.
func begin(request: Dictionary) -> void:
	_answering = request


func end() -> void:
	_answering = {}


## Host: marks the answer to the request as a pour. True if it did.
func stamp(packet: Dictionary) -> bool:
	if _answering.is_empty() or packet.has(PACKET_KEY) or String(packet.get("packet alias", "")) != "interact with item":
		return false
	if (int(packet.get("socket_number", -1)) != int(_answering.sent_from_socket)
			or int(packet.get("local_grid_index", -1)) != int(_answering.local_grid_index)
			or int(packet.get("item_id", -1)) != int(_answering.item_id)):
		return false
	packet[PACKET_KEY] = true
	return true
