## Buckshot Roulette at its recommended settings, for tools/balance_sim.gd.
extends "table.gd"

const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")
const Mode = preload("res://mod/modes/buckshot/mode.gd")
const Adapter = preload("res://mod/mutations/last_call/buckshot/adapter.gd")

## [lives, blanks] per player count. The game goes through them all before repeating one.
const BATCHES := {
	2: [[1, 2], [2, 1], [2, 2], [3, 2], [1, 1], [2, 3], [3, 3], [3, 1], [4, 2]],
	3: [[2, 3], [3, 2], [3, 3], [4, 3], [2, 2], [3, 4], [4, 4], [4, 2], [3, 1], [1, 1]],
	4: [[3, 4], [3, 2], [3, 3], [4, 3], [2, 2], [3, 4], [4, 4], [4, 2], [3, 1], [2, 1]],
}

var sawed := false
var _batches: Array = []


func title() -> String:
	return "BUCKSHOT ROULETTE"


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset))


func charges() -> int:
	return Mode.NEEDS.charges


func supplies() -> Array:
	return [Adapter.NEEDS.supply]


func left_out(players: int) -> Array:
	return [REMOTE] if players == 2 else []


func begin_run() -> void:
	_batches = []


func play_load(players: int, turn: int, final: bool) -> int:
	deal(Mode.NEEDS.items[maxi(round_load - 1, 0) % 4], players)
	if _batches.is_empty():
		_batches = BATCHES[players].duplicate()
	var batch: Array = _batches.pop_at(rng.randi_range(0, _batches.size() - 1))
	shells.clear()
	for i in batch[0]:
		shells.append("live")
	for i in batch[1]:
		shells.append("blank")
	shuffle_shells()
	send({"type": "load", "lives": batch[0], "blanks": batch[1], "round_index": 0, "final_round": final})
	return take_turns(turn)


func take_turns(turn: int) -> int:
	while not is_empty() and alive().size() > 1:
		if sits_out(turn):
			turn = next(turn)
		elif use_items(turn) or not shoot(turn):
			turn = next(turn)
	return turn if health[turn] > 0 else next(turn)


func wants(s: int, bag: Array) -> int:
	var p: float = referee.shells.p_live(s)
	var sure := p <= 0.0 or p >= 1.0
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(SMOKES):
		return SMOKES
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if health[s] <= max_health - 2 and bag.has(Items.MOONSHINE) and itch():
		return Items.MOONSHINE
	if bag.has(GLASS) and not sure:
		return GLASS
	if bag.has(PHONE) and shells.size() > 2 and itch():
		return PHONE
	if bag.has(ADRENALINE) and not steal(s).is_empty() and itch():
		return ADRENALINE
	if bag.has(JAMMER) and shells.size() > 1 and not jammable(s).is_empty() and itch():
		return JAMMER
	if bag.has(INVERTER) and p < 0.5 and (p <= 0.0 or itch(0.5)):
		return INVERTER
	if bag.has(BEER) and not sure and itch(0.6):
		return BEER
	if bag.has(REMOTE) and itch(0.3):
		return REMOTE
	if bag.has(SAW) and not sawed and (p >= 1.0 or (p > 0.5 and itch(0.7))):
		return SAW
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and p > 0.0 and p < 1.0 and itch(0.6):
		return Items.LIQUID_COURAGE
	# Hands full: pour out what they won't drink, or burn something for the fun of it.
	if bag.size() >= 6 and not itch() and unwanted(s, bag) >= 0:
		return POUR
	if bag.size() >= 6 and itch(0.4):
		for id in [Items.ROUND_ON_THE_HOUSE, Items.MOONSHINE, BEER, SMOKES]:
			if bag.has(id):
				return id
	return -1


func loot(_s: int) -> Array:
	return ([] if sawed else [SAW]) + [GLASS, SMOKES, Items.ROUND_ON_THE_HOUSE, INVERTER, BEER, PHONE]


func used(id: int) -> void:
	match id:
		SAW: sawed = true
		BEER: shells.pop_front()
		INVERTER: shells[0] = "blank" if shells[0] == "live" else "live"


## Fires. True if they go again (a blank at themselves).
func shoot(s: int) -> bool:
	var p: float = referee.shells.p_live(s)
	var at_self := p < 0.5 or (p == 0.5 and rng.randf() < 0.5)
	if not referee.shells.is_informed(s) and p > 0.0 and p < 1.0:
		var nerve: float = style.daring + (0.4 if courage.has(s) else 0.0)
		if p > 0.5 and rng.randf() < nerve:
			at_self = true
		elif p < 0.5 and rng.randf() < 0.2:
			at_self = false
	var others := alive().filter(func(o): return o != s)
	var target: int = s if at_self else others[rng.randi_range(0, others.size() - 1)]
	var shell: String = shells.pop_front()
	hit(s, target, 1 if shell == "live" else 0)
	return at_self and shell == "blank"


## `lives`: how many went off. `extra`: what a mutation adds to the event.
func hit(s: int, target: int, lives: int, extra := {}) -> void:
	var saved: bool = lives > 0 and target == s and courage.has(s)
	if saved:
		courage.erase(s)
	else:
		health[target] = maxi(health[target] - lives * (2 if sawed else 1), 0)
	var e := {
		"type": "shot", "shooter": s, "target": target, "shell": "live" if lives > 0 else "blank", "sawed": sawed,
		"saved": saved, "target_health_after": health[target],
	}
	e.merge(extra)
	send(e)
	sawed = false
