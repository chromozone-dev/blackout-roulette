## Plays thousands of made-up rounds through the mod's real referee and reports how much each
## player drinks. Run it with tools/balance.ps1 after changing what a rule costs.
##
## The table follows the game's own numbers (v2.2.0.6): shell batches, items per load, item
## limits, charges per player count, jammer and turn order. The players are the guess: they
## use items sensibly and sometimes bet against the odds (see STYLES), so read the result as
## "about this much", and compare presets rather than trusting the last digit.
extends SceneTree

const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")
const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const Moonshine = preload("res://mod/mutations/last_call/bar/moonshine.gd")
const Items = preload("res://mod/mutations/last_call/bar/items.gd")
const Barrels = preload("res://mod/mutations/double_barrel/buckshot/barrels.gd")
const BarrelTracker = preload("res://mod/mutations/double_barrel/buckshot/barrel_tracker.gd")
const DoubleBarrel = preload("res://mod/mutations/double_barrel/buckshot/adapter.gd")
const ShellTracker = preload("res://mod/sdk/gun/shell_tracker.gd")

## One drink. A shot or a chug is a whole drink, so it counts as this many sips.
const SIPS_PER_DRINK := 12

## The usual table.
const PLAYERS := 4

const SAW := 1
const GLASS := 2
const JAMMER := 3
const SMOKES := 4
const BEER := 5
const PHONE := 6
const ADRENALINE := 8
const INVERTER := 9
const REMOTE := 10
const POUR := 99 # not an item: get rid of one

## [lives, blanks] per player count. The game goes through them all before repeating one.
const BATCHES := {
	2: [[1, 2], [2, 1], [2, 2], [3, 2], [1, 1], [2, 3], [3, 3], [3, 1], [4, 2]],
	3: [[2, 3], [3, 2], [3, 3], [4, 3], [2, 2], [3, 4], [4, 4], [4, 2], [3, 1], [1, 1]],
	4: [[3, 4], [3, 2], [3, 3], [4, 3], [2, 2], [3, 4], [4, 4], [4, 2], [3, 1], [2, 1]],
}
const ITEMS_PER_LOAD := {2: [2, 4], 3: [3, 5], 4: [3, 4]}
const CHARGES := {2: [3, 4], 3: [4, 5], 4: [3, 5]}
## id -> [per player, on the table]: the game's defaults, plus ours.
const LIMITS := {
	SAW: [2, 32], GLASS: [2, 32], JAMMER: [1, 1], SMOKES: [1, 32], BEER: [8, 32], PHONE: [8, 32],
	ADRENALINE: [4, 32], INVERTER: [4, 32], REMOTE: [1, 2],
	Items.MOONSHINE: [1, 32], Items.LIQUID_COURAGE: [1, 32], Items.ROUND_ON_THE_HOUSE: [1, 32],
}
## daring: how often they shoot themselves against the odds. itchy: how often they use an item
## that isn't clearly needed.
const STYLES := {
	"careful": {"daring": 0.05, "itchy": 0.3},
	"normal": {"daring": 0.2, "itchy": 0.6},
	"reckless": {"daring": 0.4, "itchy": 0.9},
}

var rng := RandomNumberGenerator.new()
var style: Dictionary
var referee
var health := {}
var max_health := 0
var bags := {}
var courage := {}
var jammed := {} # socket -> true once their skipped turn has passed
var shells: Array[String] = []
var sawed := false
var clockwise := true
var batch_pool: Array = []
var sips := {}      # socket -> sips this round, death drink left out
var by_rule := {}   # rule -> sips over the whole run
var calls := {}     # rule -> times called
var item_uses := 0
var loads := 0
## Double Barrel (--double): `shells` holds the left and right barrel, "" once fired, and `aim` is
## the one an item or shot is about.
var double := false
var aim := 0
var fired_both := {}
var round_load := 0


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var rounds := int(args.get("rounds", 800))
	double = args.has("double")
	var charges := int(args.get("charges", DoubleBarrel.NEEDS.charges if double else 3))
	var name := String(args.get("preset", "standard"))
	rng.seed = int(args.get("seed", 1))

	print("%s%s, %d rounds each, a shot or chug = %d sips, the drink for dying not counted\n" % [name.to_upper(), " + DOUBLE BARREL" if double else "", rounds, SIPS_PER_DRINK])
	print("SIPS PER PLAYER PER ROUND")
	print("%-36s %6s %7s %7s %7s" % ["", "mean", "median", "1 in 10", "1 in 10"])
	print("%-36s %6s %7s %7s %7s" % ["", "", "", "under", "over"])
	var main := {}
	for s in ["careful", "reckless", "normal"]:
		_report("%d players, %d charges, %s" % [PLAYERS, charges, s], _run(name, PLAYERS, charges, s, rounds, false), main)
	_report("  same, with Closing Time if it's on", _run(name, PLAYERS, charges, "normal", rounds, true))
	var more := 3 if double else 5
	_report("%d players, %d charges, normal" % [PLAYERS, more], _run(name, PLAYERS, more, "normal", rounds, false))
	for n in [2, 3]:
		_report("%d players, %d charges, normal" % [n, charges], _run(name, n, charges, "normal", rounds, false))

	print("\nWHERE IT COMES FROM (%d players, %d charges, normal)" % [PLAYERS, charges])
	print("%-20s %14s %18s" % ["", "calls a round", "sips per player"])
	var ids: Array = main.by_rule.keys()
	ids.sort_custom(func(a, b): return main.by_rule[a] > main.by_rule[b])
	for id in ids:
		print("%-20s %14.2f %18.2f" % [id, main.calls[id] / float(rounds), main.by_rule[id] / float(rounds) / PLAYERS])
	print("\n%.1f loads and %.1f items used a round" % [main.loads / float(rounds), main.item_uses / float(rounds)])
	quit()


func _report(label: String, r: Dictionary, keep := {}) -> void:
	var all: Array = r.samples
	all.sort()
	var total := 0.0
	for v in all:
		total += v
	print("%-36s %6.1f %7d %7d %7d" % [label, total / all.size(), all[all.size() / 2], all[all.size() / 10], all[all.size() * 9 / 10]])
	keep.merge(r, true)


func _run(preset: String, players: int, charges: int, style_name: String, rounds: int, final: bool) -> Dictionary:
	style = STYLES[style_name]
	by_rule = {}
	calls = {}
	item_uses = 0
	loads = 0
	batch_pool = []
	var samples := []
	for i in rounds:
		_play_round(preset, players, charges if charges > 0 else rng.randi_range(CHARGES[players][0], CHARGES[players][1]), final)
		for s in sips:
			samples.append(sips[s])
	return {"samples": samples, "by_rule": by_rule, "calls": calls, "item_uses": item_uses, "loads": loads}


func _play_round(preset: String, players: int, charges: int, final: bool) -> void:
	var sockets := range(players)
	referee = Referee.new(Rules.new().preset(preset), {}, BarrelTracker.new() if double else ShellTracker.new())
	fired_both = {}
	round_load = 0
	aim = 0
	referee.set_players(sockets)
	max_health = charges
	courage = {}
	jammed = {}
	clockwise = true
	for s in sockets:
		health[s] = charges
		bags[s] = []
		sips[s] = 0
	for s in health.keys():
		if s >= players:
			health.erase(s)
			bags.erase(s)
			sips.erase(s)

	var turn := rng.randi_range(0, players - 1)
	while _alive().size() > 1:
		turn = _play_load(players, turn, final)
	var winner: int = _alive()[0]
	_send({"type": "round_won", "winner": winner, "health": health[winner], "max_health": max_health})


## Hands out items, loads the gun and plays until it's empty. Returns whose turn is next.
func _play_load(players: int, turn: int, final: bool) -> int:
	loads += 1
	var amount := rng.randi_range(ITEMS_PER_LOAD[players][0], ITEMS_PER_LOAD[players][1])
	if double: # the first grab of a round comes on top of the four that repeat
		amount = DoubleBarrel.NEEDS.items[maxi(round_load - 1, 0) % 4]
		round_load += 1
	for s in _alive():
		for i in amount:
			_grab(s, players)
	if double:
		return _play_two_shells(turn, final)
	if batch_pool.is_empty():
		batch_pool = BATCHES[players].duplicate()
	var batch: Array = batch_pool.pop_at(rng.randi_range(0, batch_pool.size() - 1))
	shells.clear()
	for i in batch[0]:
		shells.append("live")
	for i in batch[1]:
		shells.append("blank")
	for i in range(shells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := shells[i]
		shells[i] = shells[j]
		shells[j] = t
	_send({"type": "load", "lives": batch[0], "blanks": batch[1], "round_index": 0, "final_round": final})

	while not shells.is_empty() and _alive().size() > 1:
		if jammed.has(turn) and not jammed[turn]:
			jammed[turn] = true
			turn = _next(turn)
			continue
		jammed.erase(turn)
		if _use_items(turn):
			turn = _next(turn)
			break
		if not _shoot(turn):
			turn = _next(turn)
	return turn if health[turn] > 0 else _next(turn)


func _play_two_shells(turn: int, final: bool) -> int:
	shells.clear()
	shells.append_array(["live", "blank"] if rng.randf() < 0.5 else ["blank", "live"])
	_send({"type": "load", "lives": 1, "blanks": 1, "round_index": 0, "final_round": final})
	while "live" in shells and _alive().size() > 1:
		if jammed.has(turn) and not jammed[turn]:
			jammed[turn] = true
			turn = _next(turn)
			continue
		jammed.erase(turn)
		if _use_items(turn) or not _fire_barrel(turn):
			turn = _next(turn)
	return turn if health[turn] > 0 else _next(turn)


## The odds of a barrel, as a player sees them.
func _odds(s: int, barrel: int) -> float:
	referee.shells.aim(barrel)
	return referee.shells.p_live(s)


func _loaded() -> Array:
	return [0, 1].filter(func(b): return shells[b] != "")


## Double Barrel's items: check first, saw for a sure hit, turn the blank into a second live and
## let both go, rack a barrel now and then.
func _wants_double(s: int, bag: Array) -> int:
	var left := _loaded()
	aim = left[rng.randi_range(0, left.size() - 1)]
	var known := _odds(s, aim) != 0.5
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(SMOKES):
		return SMOKES
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if hurt and bag.has(Items.MOONSHINE) and _itch(0.6):
		return Items.MOONSHINE
	if bag.has(GLASS) and not known:
		return GLASS
	if bag.has(ADRENALINE) and not _steal(s).is_empty() and _itch():
		return ADRENALINE
	if bag.has(JAMMER) and not _jammable(s).is_empty() and _itch():
		return JAMMER
	if bag.has(INVERTER) and known and left.size() == 2 and not fired_both.has(s):
		aim = left.filter(func(b): return _odds(s, b) == 0.0).front() if left.any(func(b): return _odds(s, b) == 0.0) else -1
		if aim >= 0:
			return INVERTER
		aim = left[0]
	if bag.has(BEER) and not known and _itch(0.4):
		return BEER
	if bag.has(REMOTE) and _itch(0.3):
		return REMOTE
	if bag.has(SAW) and not sawed and (known or _itch(0.3)):
		return SAW
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and not known and _itch(0.6):
		return Items.LIQUID_COURAGE
	if bag.size() >= 5 and not _itch() and _unwanted(s, bag) >= 0:
		return POUR
	return -1


## Fires. True if they go again.
func _fire_barrel(s: int) -> bool:
	var left := _loaded()
	var others := _alive().filter(func(o): return o != s)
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
	var saved: bool = hits > 0 and target == s and courage.has(s)
	if saved:
		courage.erase(s)
	else:
		health[target] = maxi(health[target] - hits * (2 if sawed else 1), 0)
	_send({
		"type": "shot", "shooter": s, "target": target, "shell": "live" if hits > 0 else "blank", "sawed": sawed,
		"saved": saved, "target_health_after": health[target], "barrel": aim, "both": aim == Barrels.BOTH,
	})
	sawed = false
	return target == s and hits == 0


func _grab(s: int, players: int) -> void:
	if bags[s].size() >= 8:
		return
	var pool := []
	for id in LIMITS:
		if id == REMOTE and players == 2 or double and id == PHONE:
			continue
		var on_table := 0
		for o in bags:
			on_table += bags[o].count(id)
		if bags[s].count(id) < LIMITS[id][0] and on_table < LIMITS[id][1]:
			pool.append(id)
	bags[s].append(pool[rng.randi_range(0, pool.size() - 1)])


## One player's items before they shoot. True if they racked the last shell with a beer.
func _use_items(s: int) -> bool:
	for step in 12:
		var id := _wants_double(s, bags[s]) if double else _wants(s, bags[s])
		if id < 0:
			return false
		if id == POUR:
			id = _unwanted(s, bags[s])
			bags[s].erase(id)
			_send({"type": "discard", "user": s, "item": id})
			continue
		var victim := -1
		bags[s].erase(id)
		if id == ADRENALINE:
			_item(s, id, -1)
			var pick := _steal(s)
			victim = pick[0]
			id = pick[1]
			bags[victim].erase(id)
		_item(s, id, victim)
		if not "live" in shells if double else shells.is_empty():
			return true
	return false


## The item they'd use now, or -1 to shoot.
func _wants(s: int, bag: Array) -> int:
	var p: float = referee.shells.p_live(s)
	var sure := p <= 0.0 or p >= 1.0
	var hurt: bool = health[s] < max_health
	if hurt and bag.has(SMOKES):
		return SMOKES
	if hurt and bag.has(Items.ROUND_ON_THE_HOUSE):
		return Items.ROUND_ON_THE_HOUSE
	if health[s] <= max_health - 2 and bag.has(Items.MOONSHINE) and _itch():
		return Items.MOONSHINE
	if bag.has(GLASS) and not sure:
		return GLASS
	if bag.has(PHONE) and shells.size() > 2 and _itch():
		return PHONE
	if bag.has(ADRENALINE) and not _steal(s).is_empty() and _itch():
		return ADRENALINE
	if bag.has(JAMMER) and shells.size() > 1 and not _jammable(s).is_empty() and _itch():
		return JAMMER
	if bag.has(INVERTER) and p < 0.5 and (p <= 0.0 or _itch(0.5)):
		return INVERTER
	if bag.has(BEER) and not sure and _itch(0.6):
		return BEER
	if bag.has(REMOTE) and _itch(0.3):
		return REMOTE
	if bag.has(SAW) and not sawed and (p >= 1.0 or (p > 0.5 and _itch(0.7))):
		return SAW
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and p > 0.0 and p < 1.0 and _itch(0.6):
		return Items.LIQUID_COURAGE
	# Hands full: pour out what they won't drink, or burn something for the fun of it.
	if bag.size() >= 6 and not _itch() and _unwanted(s, bag) >= 0:
		return POUR
	if bag.size() >= 6 and _itch(0.4):
		for id in [Items.ROUND_ON_THE_HOUSE, Items.MOONSHINE, BEER, SMOKES]:
			if bag.has(id):
				return id
	return -1


func _unwanted(s: int, bag: Array) -> int:
	if bag.has(Items.MOONSHINE):
		return Items.MOONSHINE
	return Items.LIQUID_COURAGE if courage.has(s) and bag.has(Items.LIQUID_COURAGE) else -1


func _itch(scale := 1.0) -> bool:
	return rng.randf() < style.itchy * scale


func _steal(s: int) -> Array:
	for id in [SAW, GLASS, SMOKES, Items.ROUND_ON_THE_HOUSE, INVERTER, BEER, PHONE]:
		if id == SAW and sawed:
			continue
		if id in [SMOKES, Items.ROUND_ON_THE_HOUSE] and health[s] >= max_health:
			continue
		for o in _alive():
			if o != s and bags[o].has(id) and not (double and id == INVERTER):
				return [o, id]
	return []


func _item(s: int, id: int, victim: int) -> void:
	item_uses += 1
	var e := {
		"type": "item", "user": s, "item": id, "stolen_from": victim, "chamber": shells[aim], "barrel": aim if double and id in Barrels.AIMED_ITEMS else -1,
		"health": health[s], "max_health": max_health, "phone_index": -1, "phone_shell": "",
		"next_socket": _next(s), "moonshine_delta": 0, "moonshine_good": false,
	}
	match id:
		PHONE:
			if shells.size() > 2:
				var i := rng.randi_range(2, shells.size() - 1)
				e.phone_index = i + 1
				e.phone_shell = shells[i]
		Items.MOONSHINE:
			var roll := rng.randf()
			e.moonshine_delta = Moonshine.outcome(health[s], max_health, roll)
			e.moonshine_good = roll < Moonshine.GOOD_CHANCE
	_send(e)
	match id:
		SAW: sawed = true
		SMOKES, Items.ROUND_ON_THE_HOUSE: health[s] = mini(health[s] + 1, max_health)
		Items.MOONSHINE: health[s] += int(e.moonshine_delta)
		Items.LIQUID_COURAGE: courage[s] = true
		BEER:
			if double:
				shells[aim] = ""
			else:
				shells.pop_front()
		INVERTER: shells[aim] = "blank" if shells[aim] == "live" else "live"
		REMOTE: clockwise = not clockwise
		JAMMER:
			var targets := _jammable(s)
			var t: int = targets[rng.randi_range(0, targets.size() - 1)]
			jammed[t] = false
			_send({"type": "jam", "user": s, "target": t})


## Fires. True if they go again (a blank at themselves).
func _shoot(s: int) -> bool:
	var p: float = referee.shells.p_live(s)
	var at_self := p < 0.5 or (p == 0.5 and rng.randf() < 0.5)
	if not referee.shells.is_informed(s) and p > 0.0 and p < 1.0:
		var nerve: float = style.daring + (0.4 if courage.has(s) else 0.0)
		if p > 0.5 and rng.randf() < nerve:
			at_self = true
		elif p < 0.5 and rng.randf() < 0.2:
			at_self = false
	var others := _alive().filter(func(o): return o != s)
	var target: int = s if at_self else others[rng.randi_range(0, others.size() - 1)]
	var shell: String = shells.pop_front()
	var saved: bool = shell == "live" and at_self and courage.has(s)
	if saved:
		courage.erase(s)
	elif shell == "live":
		health[target] = maxi(health[target] - (2 if sawed else 1), 0)
	_send({
		"type": "shot", "shooter": s, "target": target, "shell": shell, "sawed": sawed,
		"saved": saved, "target_health_after": health[target],
	})
	sawed = false
	return at_self and shell == "blank"


func _alive() -> Array:
	return health.keys().filter(func(s): return health[s] > 0)


func _jammable(s: int) -> Array:
	return _alive().filter(func(o): return o != s and not jammed.has(o))


func _next(s: int) -> int:
	var n := health.size()
	for i in range(1, n + 1):
		var o := posmod(s + (i if clockwise else -i), n)
		if health[o] > 0:
			return o
	return s


func _send(event: Dictionary) -> void:
	for call in referee.handle(event):
		if call.rule != "closing_time":
			calls[call.rule] = int(calls.get(call.rule, 0)) + 1
		if call.rule == "flatline":
			continue
		for d in call.drinks:
			_pour(d.socket, call.rule, _in_sips(d.kind, d.count))
		if not call.handout.is_empty():
			# Handed to one of the others, whoever they fancy.
			var others := sips.keys().filter(func(o): return o != call.subject)
			_pour(others[rng.randi_range(0, others.size() - 1)], call.rule, _in_sips(call.handout.kind, call.handout.count))


func _pour(s: int, rule: String, n: int) -> void:
	sips[s] += n
	by_rule[rule] = int(by_rule.get(rule, 0)) + n


func _in_sips(kind: String, count: int) -> int:
	match kind:
		Drinks.SHOT: return count * SIPS_PER_DRINK
		Drinks.CHUG, Drinks.FINISH: return SIPS_PER_DRINK
	return count
