## Liquid Courage: after you drink it, the next live round you fire at yourself this round costs
## no charge (you still black out and come round, like any live hit).
##
## Every player tracks who's drunk it, from the item packets everyone sees, so their game can
## grey the flask out for someone who's already brave. The host decides each shot: it stamps
## "saved" on the game's "shoot user" packet before it goes out, and every player skips the
## damage for a stamped shot. Players without the mod never get this item (sdk/roster.gd).
extends RefCounted

const Items = preload("items.gd")

const ID := Items.LIQUID_COURAGE
const PACKET_KEY := "blackout_courage"

## socket -> true while that player's courage is unspent.
var brave := {}


func drink(socket: int) -> void:
	brave[socket] = true


func has(socket: int) -> bool:
	return brave.has(socket)


## A new round: courage doesn't carry over.
func clear() -> void:
	brave.clear()


static func is_shoot_packet(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "shoot user"


## Host: marks the shot as saved (or not), once, and spends the shooter's courage if it is.
## True if this shot is saved.
func stamp(packet: Dictionary) -> bool:
	if not is_shoot_packet(packet) or packet.has(PACKET_KEY):
		return false
	var shooter := int(packet.get("shooter_socket_self", -1))
	var saved: bool = (shooter == int(packet.get("shooter_socket_target", -2))
		and String(packet.get("shooter_shell", "")) == "live" and has(shooter))
	packet[PACKET_KEY] = saved
	if saved:
		brave.erase(shooter)
	return saved


static func saved(packet: Dictionary) -> bool:
	return bool(packet.get(PACKET_KEY, false))


## Clients: the host saved this shooter, so their courage is spent here too.
func spend(socket: int) -> void:
	brave.erase(socket)
