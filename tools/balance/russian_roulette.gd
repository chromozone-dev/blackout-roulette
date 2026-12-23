## Russian Roulette at its recommended settings, for tools/balance_sim.gd. Nobody picks a target here, so
## it's the items that make the difference.
extends "table.gd"

const Mode = preload("res://mod/modes/russian_roulette/mode.gd")
const Cylinder = preload("res://mod/modes/russian_roulette/cylinder.gd")
const Odds = preload("res://mod/modes/russian_roulette/odds.gd")
const Adapter = preload("res://mod/mutations/last_call/russian_roulette/adapter.gd")
const Referee = preload("res://mod/mutations/last_call/russian_roulette/referee.gd")
const Rules = preload("res://mod/mutations/last_call/russian_roulette/rulebook.gd")


func title() -> String:
	return "RUSSIAN ROULETTE"


func charges() -> int:
	return Mode.NEEDS.charges


func more_charges() -> int:
	return 3


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset), {}, Odds.new())


func left_out(players: int) -> Array:
	return Mode.NEEDS.without + Adapter.NEEDS.without + ([REMOTE] if players == 2 else [])


func supplies() -> Array:
	return [Mode.NEEDS.supply, Adapter.NEEDS.supply]


func play_load(players: int, turn: int, final: bool) -> int:
	# The first grab of a round comes on top of the four that repeat.
	deal(Mode.NEEDS.items[maxi(round_load - 1, 0) % 4], players)
	shells.assign(Cylinder.spun(Cylinder.LIVES, rng))
	send({"type": "load", "lives": Cylinder.LIVES, "blanks": Cylinder.CHAMBERS - Cylinder.LIVES, "round_index": 0, "final_round": final})
	while alive().size() > 1:
		use_items(turn)
		var bang := _pull(turn)
		turn = next(turn)
		if bang or Cylinder.is_spent(shells):
			break
	return turn


func is_empty() -> bool:
	return false # an item can't end a load here: you still have to pull


func wants(s: int, bag: Array) -> int:
	var p: float = referee.shells.p_live(s)
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if hurt and bag.has(Items.MOONSHINE) and itch():
		return Items.MOONSHINE
	if bag.has(INVERTER) and (p > 0.5 or (p > 0.0 and itch(0.05))):
		return INVERTER
	if bag.has(PHONE) and shells.size() > 2 and itch():
		return PHONE
	if bag.has(ADRENALINE) and not steal(s).is_empty() and (p > 0.5 or itch()):
		return ADRENALINE
	if bag.has(REMOTE) and itch(0.3):
		return REMOTE
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and p > 0.0 and (p >= 0.5 or itch(p)):
		return Items.LIQUID_COURAGE
	# Hands full: pour out what they won't drink, or burn something for the fun of it.
	if bag.size() >= 6 and not itch() and unwanted(s, bag) >= 0:
		return POUR
	if bag.size() >= 5 and itch(0.4):
		for id in [Items.ROUND_ON_THE_HOUSE, Items.MOONSHINE]:
			if bag.has(id):
				return id
	return -1


func loot(s: int) -> Array:
	return ([INVERTER] if referee.shells.p_live(s) > 0.5 else []) + [Items.ROUND_ON_THE_HOUSE, PHONE]


func used(id: int) -> void:
	if id == INVERTER:
		shells[0] = "blank" if shells[0] == "live" else "live"


## True if it went off.
func _pull(s: int) -> bool:
	var live: bool = shells.pop_front() == "live"
	var saved := live and courage.has(s)
	if saved:
		courage.erase(s)
	elif live:
		health[s] -= 1
	send({
		"type": "shot", "shooter": s, "target": s, "shell": "live" if live else "blank", "sawed": false,
		"saved": saved, "target_health_after": health[s],
	})
	return live
