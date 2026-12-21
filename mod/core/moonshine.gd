## Moonshine: Blackout Roulette's first item. It takes over the game's unused item slot 7
## (singleplayer's expired medicine, which multiplayer ships but never hands out) and plays it
## like the medicine: a coin flip between +2 charges and -1.
##
## Unlike the medicine it can't kill you: at 1 charge a bad batch just does nothing. The host
## rolls and stamps the result on the item packet so every player applies the same outcome.
extends RefCounted

const ID := 7
## Key the host adds to the game's "interact with item" packet. Players without the mod never
## see item 7 (items stay off unless everyone has the mod), and would ignore the key anyway.
const PACKET_KEY := "blackout_moonshine"
const GOOD_CHANCE := 0.5
const GOOD := 2
const BAD := -1

const NAME := "MOONSHINE"
const DESCRIPTION := "50% CHANCE TO REGAIN 2 CHARGES.\nIF NOT, LOSE 1. CAN'T KILL YOU.\nTAKE A SHOT EITHER WAY."


## The change in charges. `roll` is uniform in [0, 1). Never heals past `max_health` (the
## round's starting charges, the same cap as cigarettes) and never drops below 1.
static func outcome(health: int, max_health: int, roll: float) -> int:
	if roll < GOOD_CHANCE:
		return clampi(GOOD, 0, maxi(max_health - health, 0))
	return BAD if health > 1 else 0


## Stamps the host's roll on an outgoing item packet, once. True if it stamped.
static func stamp(packet: Dictionary, health: int, max_health: int, roll: float) -> bool:
	if packet.has(PACKET_KEY):
		return false
	packet[PACKET_KEY] = {"delta": outcome(health, max_health, roll), "good": roll < GOOD_CHANCE}
	return true


static func is_use_packet(packet: Dictionary) -> bool:
	return String(packet.get("packet alias", "")) == "interact with item" and int(packet.get("item_id", -1)) == ID


static func delta_of(packet: Dictionary) -> int:
	var m = packet.get(PACKET_KEY, {})
	return int(m.get("delta", 0)) if m is Dictionary else 0


static func good_of(packet: Dictionary) -> bool:
	var m = packet.get(PACKET_KEY, {})
	return bool(m.get("good", false)) if m is Dictionary else false
