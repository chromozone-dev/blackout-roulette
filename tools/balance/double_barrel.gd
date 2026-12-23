## Buckshot Roulette with Double Barrel, at its recommended settings, for tools/balance_sim.gd.
## `shells` holds the left and right barrel, "" once fired, and `aim` is the one an item or shot is about.
extends "buckshot.gd"

const Barrels = preload("res://mod/mutations/double_barrel/buckshot/barrels.gd")
const BarrelTracker = preload("res://mod/mutations/double_barrel/buckshot/barrel_tracker.gd")
const DoubleBarrel = preload("res://mod/mutations/double_barrel/buckshot/adapter.gd")

var aim := 0
var fired_both := {}


func title() -> String:
	return super() + " + DOUBLE BARREL"


func charges() -> int:
	return DoubleBarrel.NEEDS.charges


func more_charges() -> int:
	return 3


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset), {}, BarrelTracker.new())


func left_out(players: int) -> Array:
	return super(players) + [PHONE]


func begin_round() -> void:
	fired_both = {}
	aim = 0


func play_load(players: int, turn: int, final: bool) -> int:
	# The first grab of a round comes on top of the four that repeat.
	deal(DoubleBarrel.NEEDS.items[maxi(round_load - 1, 0) % 4], players)
	shells.clear()
	shells.append_array(["live", "blank"] if rng.randf() < 0.5 else ["blank", "live"])
	send({"type": "load", "lives": 1, "blanks": 1, "round_index": 0, "final_round": final})
	return take_turns(turn)


func is_empty() -> bool:
	return not "live" in shells


## The odds of a barrel, as a player sees them.
func _odds(s: int, barrel: int) -> float:
	referee.shells.aim(barrel)
	return referee.shells.p_live(s)


func _loaded() -> Array:
	return [0, 1].filter(func(b): return shells[b] != "")


## Check first, saw for a sure hit, turn the blank into a second live and let both go, rack a barrel now
## and then.
func wants(s: int, bag: Array) -> int:
	var left := _loaded()
	aim = left[rng.randi_range(0, left.size() - 1)]
	var known := _odds(s, aim) != 0.5
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(SMOKES):
		return SMOKES
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if hurt and bag.has(Items.MOONSHINE) and itch(0.6):
		return Items.MOONSHINE
	if bag.has(GLASS) and not known:
		return GLASS
	if bag.has(ADRENALINE) and not steal(s).is_empty() and itch():
		return ADRENALINE
	if bag.has(JAMMER) and not jammable(s).is_empty() and itch():
		return JAMMER
	if bag.has(INVERTER) and known and left.size() == 2 and not fired_both.has(s):
		aim = left.filter(func(b): return _odds(s, b) == 0.0).front() if left.any(func(b): return _odds(s, b) == 0.0) else -1
		if aim >= 0:
			return INVERTER
		aim = left[0]
	if bag.has(BEER) and not known and itch(0.4):
		return BEER
	if bag.has(REMOTE) and itch(0.3):
		return REMOTE
	if bag.has(SAW) and not sawed and (known or itch(0.3)):
		return SAW
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and not known and itch(0.6):
		return Items.LIQUID_COURAGE
	if bag.size() >= 5 and not itch() and unwanted(s, bag) >= 0:
		return POUR
	return -1


func loot(s: int) -> Array:
	return super(s).filter(func(id): return id != INVERTER)


func chamber() -> String:
	return shells[aim]


func add_to_item(e: Dictionary) -> Dictionary:
	e["barrel"] = aim if e.item in Barrels.AIMED_ITEMS else -1
	return e


func used(id: int) -> void:
	match id:
		SAW: sawed = true
		BEER: shells[aim] = ""
		INVERTER: shells[aim] = "blank" if shells[aim] == "live" else "live"


func shoot(s: int) -> bool:
	var left := _loaded()
	var others := alive().filter(func(o): return o != s)
	var target: int = others[rng.randi_range(0, others.size() - 1)]
	var lives := left.filter(func(b): return _odds(s, b) == 1.0)
	var blanks := left.filter(func(b): return _odds(s, b) == 0.0)
	if left.size() == 2 and not fired_both.has(s) and (lives.size() == 2 or (lives.is_empty() and rng.randf() < 0.1 + style.daring)):
		aim = Barrels.BOTH
	elif not blanks.is_empty(): # a free turn before the sure hit
		aim = blanks[0]
		target = s
	elif not lives.is_empty():
		aim = lives[0]
	else:
		aim = left[rng.randi_range(0, 1)]
		if rng.randf() < 0.4 + style.daring + (0.3 if courage.has(s) else 0.0) - (0.4 if sawed else 0.0):
			target = s
	var fired := left if aim == Barrels.BOTH else [aim]
	var hits := fired.filter(func(b): return shells[b] == "live").size()
	for b in fired:
		shells[b] = ""
	if aim == Barrels.BOTH:
		fired_both[s] = true
	hit(s, target, hits, {"barrel": aim, "both": aim == Barrels.BOTH})
	return target == s and hits == 0
