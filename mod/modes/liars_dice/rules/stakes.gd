## What a hand is played for: the settings, and what they do to someone's charges and dice. Pure logic.
extends RefCounted

## Dice each, at the start of a round.
const DICE := 5

## "cost": what losing a hand costs.
const CHARGE := "charge" # a charge. Always five dice
const DIE := "die"       # a die. Your last one costs a charge too, and gets you five new ones
const BOTH := "both"     # a charge and a die, but never the last one: whoever has a charge plays
const COSTS := [CHARGE, DIE, BOTH]

## "spot_on": the third call, that the bid is exactly right, and what being right does. Being wrong is losing.
const OFF := "off"
const BACK := "back"     # the caller gets back what losing costs, up to what they started with
const OTHERS := "others" # everyone else loses
const SPOT_ONS := [OFF, BACK, OTHERS]

const USUAL := {"cost": CHARGE, "spot_on": OTHERS}


## Settings from a file or a packet, with the usual ones for what's missing or makes no sense.
static func read(data: Dictionary) -> Dictionary:
	var out := USUAL.duplicate()
	if data.get("cost") in COSTS:
		out.cost = data.cost
	if data.get("spot_on") in SPOT_ONS:
		out.spot_on = data.spot_on
	return out


## What someone with `health` charges and `dice` has after losing: {health, dice}. Out means neither.
static func after_losing(cost: String, health: int, dice: int) -> Dictionary:
	match cost:
		CHARGE:
			health -= 1
		DIE:
			dice -= 1
			if dice <= 0:
				health -= 1
				dice = DICE
		BOTH:
			health -= 1
			dice = maxi(dice - 1, 1)
	return {"health": health, "dice": dice} if health > 0 else {"health": 0, "dice": 0}


## And after getting it back.
static func after_regaining(cost: String, health: int, dice: int, max_health: int) -> Dictionary:
	if cost != DIE:
		health = maxi(health, mini(health + 1, max_health)) # never less than an item left them with
	if cost != CHARGE:
		dice = mini(dice + 1, DICE)
	return {"health": health, "dice": dice}
