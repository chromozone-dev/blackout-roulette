## Russian Roulette at its recommended settings, for tools/balance_sim.gd. Nobody picks a target here, so
## it's the items that make the difference.
extends "table.gd"

const Mode = preload("res://mod/modes/russian_roulette/mode.gd")
const Cylinder = preload("res://mod/modes/russian_roulette/cylinder.gd")
const Own = preload("res://mod/modes/russian_roulette/items/catalog.gd")
const Odds = preload("res://mod/modes/russian_roulette/odds.gd")
const Adapter = preload("res://mod/mutations/last_call/russian_roulette/adapter.gd")
const Referee = preload("res://mod/mutations/last_call/russian_roulette/referee.gd")
const Rules = preload("res://mod/mutations/last_call/russian_roulette/rulebook.gd")

var _pulls := 1 # how many whoever's turn it is still has to do
var _turn := 0
var _tag := {}  # {by, on}: who gets the gun after whom


func title() -> String:
	return "RUSSIAN ROULETTE"


func charges() -> int:
	return Mode.NEEDS.charges


func more_charges() -> int:
	return 3


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset), {}, Odds.new())


func left_out(players: int) -> Array:
	return Mode.NEEDS.without + Adapter.NEEDS.without + ([REMOTE] if players == 2 else []) + ([Own.TOE_TAG] if alive().size() < 3 else [])


func begin_round() -> void:
	_tag = {}


func limits() -> Dictionary:
	var out := super().duplicate()
	for item in Own.CATALOG:
		out[item.id] = [item.per_player, item.on_table]
	return out


func supplies() -> Array:
	return [Mode.NEEDS.supply, Adapter.NEEDS.supply]


func play_load(players: int, turn: int, final: bool) -> int:
	# The first grab of a round comes on top of the four that repeat.
	deal(Mode.NEEDS.items[maxi(round_load - 1, 0) % 4], players)
	shells.assign(Cylinder.spun(Cylinder.LIVES, rng))
	send({"type": "load", "lives": Cylinder.LIVES, "blanks": Cylinder.CHAMBERS - Cylinder.LIVES, "round_index": 0, "final_round": final})
	while alive().size() > 1:
		_pulls = 1
		_turn = turn
		use_items(turn)
		var bang := false
		while _pulls > 0 and not bang and not Cylinder.is_spent(shells):
			_pulls -= 1
			bang = _pull(turn)
		turn = next(turn)
		_tag = {}
		if bang or Cylinder.is_spent(shells):
			break
	return turn


func is_empty() -> bool:
	return false # an item can't end a load here: you still have to pull


## Whoever's tagged, whichever way it goes round.
func next(s: int, turned := false) -> int:
	return _tag.on if _tag.get("by", -1) == s and health[_tag.on] > 0 else super(s, turned)


func wants(s: int, bag: Array) -> int:
	if _pulls == 0:
		return -1 # heads: it's passed them by
	var p: float = referee.shells.p_live(s)
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if hurt and bag.has(Items.MOONSHINE) and itch():
		return Items.MOONSHINE
	if bag.has(Own.DENTISTS_MIRROR) and p > 0.0 and p < 1.0 and (p >= 0.3 or itch(0.5)):
		return Own.DENTISTS_MIRROR
	if bag.has(Own.TOE_TAG) and _tag.is_empty() and alive().size() > 2 and itch(0.6):
		return Own.TOE_TAG
	if bag.has(Own.GUN_OIL) and (p >= 0.5 or (p >= 0.33 and itch())):
		return Own.GUN_OIL
	if bag.has(INVERTER) and (p > 0.5 or (p > 0.0 and itch(0.05))):
		return INVERTER
	if bag.has(Own.BAD_PENNY) and (p > 0.5 or itch(0.25)):
		return Own.BAD_PENNY
	if bag.has(Own.LOOSE_ROUND) and shells.size() > 2 and itch(0.6):
		return Own.LOOSE_ROUND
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
	var p: float = referee.shells.p_live(s)
	return ([INVERTER] if p > 0.5 else []) + ([Own.DENTISTS_MIRROR] if p >= 0.3 and p < 1.0 else []) + [Items.ROUND_ON_THE_HOUSE, PHONE]


func used(id: int) -> void:
	match id:
		INVERTER: shells[0] = "blank" if shells[0] == "live" else "live"
		Own.GUN_OIL: shells.assign(Cylinder.spun_again(shells, rng))
		Own.LOOSE_ROUND: Cylinder.slip_in(shells, rng)
		Own.BAD_PENNY: _pulls = 0 if rng.randf() < 0.5 else _pulls + 1
		Own.TOE_TAG:
			var others := alive().filter(func(o): return o != _turn)
			_tag = {"by": _turn, "on": others[rng.randi_range(0, others.size() - 1)]}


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
