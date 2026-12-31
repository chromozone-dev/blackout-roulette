## A made-up table for tools/balance_sim.gd: players with charges and items, taking turns, and a real
## referee writing down what they drink. Each gamemode extends this with how it's played.
##
## The numbers are the game's own (v2.2.0.6): items per load, item limits, turn order. The players are
## the guess: they use items sensibly and sometimes push their luck (STYLES).
extends RefCounted

const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const Moonshine = preload("res://mod/mutations/last_call/bar/moonshine.gd")
const Items = preload("res://mod/mutations/last_call/bar/items.gd")

## One drink, and so a chug.
const SIPS_PER_DRINK := 12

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
var clockwise := true
var round_load := 0 # loads so far this round
var _handed := {}   # item id -> how many of it were dealt this round
var sips := {}      # socket -> sips this round. A chug is a whole drink's worth
var shots := {}     # socket -> shots this round
var by_rule := {}   # rule -> [sips, shots] over the whole run
var calls := {}     # rule -> times called
var item_uses := 0
var loads := 0


# --- What a gamemode fills in ------------------------------------------------------------------------------

func title() -> String:
	return ""


## The usual charges, and more of them for comparison.
func charges() -> int:
	return 3


func more_charges() -> int:
	return 5


## What this many players usually have.
func usual(_players: int) -> int:
	return charges()


## Rounds in a game.
func rounds() -> int:
	return 3


func make_referee(_preset: String):
	return null


## How long a round was in the last run.
func tempo(rounds: int) -> String:
	return "%.1f loads and %.1f items used a round" % [loads / float(rounds), item_uses / float(rounds)]


## Item ids that aren't dealt.
func left_out(_players: int) -> Array:
	return []


## {item id: [per player, on the table]}
func limits() -> Dictionary:
	return LIMITS


## [{item id: how many there are of it each round}]
func supplies() -> Array:
	return []


## Hands out items, loads the gun and plays until it's empty. Returns whose turn is next.
func play_load(_players: int, turn: int, _final: bool) -> int:
	return turn


## Is this load over?
func is_empty() -> bool:
	return shells.is_empty()


## The item they'd use now, or -1 to shoot.
func wants(_s: int, _bag: Array) -> int:
	return -1


## What's worth stealing, best first.
func loot(_s: int) -> Array:
	return []


# --- A run ---------------------------------------------------------------------------------------------------

## Whole games. {sips, shots: [per player and game], ..}
func run(preset: String, players: int, with_charges: int, style_name: String, games: int) -> Dictionary:
	style = STYLES[style_name]
	by_rule = {}
	calls = {}
	item_uses = 0
	loads = 0
	begin_run()
	var out := {"sips": [], "shots": []}
	for i in games:
		var game := {"sips": {}, "shots": {}}
		for n in rounds():
			_play_round(preset, players, with_charges, n == rounds() - 1)
			for s in players:
				game.sips[s] = game.sips.get(s, 0) + sips.get(s, 0)
				game.shots[s] = game.shots.get(s, 0) + shots.get(s, 0)
		for kind in game:
			out[kind].append_array(game[kind].values())
	out.merge({"by_rule": by_rule, "calls": calls, "tempo": tempo(games * rounds())})
	return out


func begin_run() -> void:
	pass


func begin_round() -> void:
	pass


func _play_round(preset: String, players: int, with_charges: int, final: bool) -> void:
	var sockets := range(players)
	referee = make_referee(preset)
	referee.set_players(sockets)
	begin_round()
	round_load = 0
	_handed = {}
	max_health = with_charges
	courage = {}
	jammed = {}
	clockwise = true
	for of_everyone in [health, bags, sips, shots]:
		of_everyone.clear()
	for s in sockets:
		health[s] = with_charges
		bags[s] = []
		sips[s] = 0
		shots[s] = 0

	var turn := rng.randi_range(0, players - 1)
	while alive().size() > 1:
		loads += 1
		turn = play_load(players, turn, final)
		round_load += 1
	var winner: int = alive()[0] if not alive().is_empty() else -1
	send({"type": "round_won", "winner": winner, "health": health.get(winner, 0), "max_health": max_health})


# --- Items ----------------------------------------------------------------------------------------------------

## Everyone still in takes this many from their briefcase.
func deal(amount: int, players: int) -> void:
	for s in alive():
		for i in amount:
			_grab(s, players)


func _grab(s: int, players: int) -> void:
	if bags[s].size() >= 8:
		return
	var pool := []
	var out := left_out(players)
	var most := limits()
	for id in most:
		if id in out or supplies().any(func(has): return _handed.get(id, 0) >= has.get(id, 1 << 30)):
			continue
		var on_table := 0
		for o in bags:
			on_table += bags[o].count(id)
		if bags[s].count(id) < most[id][0] and on_table < most[id][1]:
			pool.append(id)
	if pool.is_empty():
		return
	var got: int = pool[rng.randi_range(0, pool.size() - 1)]
	bags[s].append(got)
	_handed[got] = _handed.get(got, 0) + 1


## One player's items before they shoot. True if that ended the load.
func use_items(s: int) -> bool:
	for step in 12:
		var id := wants(s, bags[s])
		if id < 0:
			return false
		if id == POUR:
			id = unwanted(s, bags[s])
			bags[s].erase(id)
			send({"type": "discard", "user": s, "item": id})
			continue
		var victim := -1
		bags[s].erase(id)
		if id == ADRENALINE:
			_item(s, id, -1)
			var pick := steal(s)
			victim = pick[0]
			id = pick[1]
			bags[victim].erase(id)
		_item(s, id, victim)
		if is_empty():
			return true
	return false


func unwanted(s: int, bag: Array) -> int:
	if bag.has(Items.MOONSHINE):
		return Items.MOONSHINE
	return Items.LIQUID_COURAGE if courage.has(s) and bag.has(Items.LIQUID_COURAGE) else -1


func itch(scale := 1.0) -> bool:
	return rng.randf() < style.itchy * scale


## [who from, item id], or [] if there's nothing they want.
func steal(s: int) -> Array:
	for id in loot(s):
		if id in [SMOKES, Items.ROUND_ON_THE_HOUSE] and health[s] >= max_health:
			continue
		for o in alive():
			if o != s and bags[o].has(id):
				return [o, id]
	return []


func jammable(s: int) -> Array:
	return alive().filter(func(o): return o != s and not jammed.has(o))


func _item(s: int, id: int, victim: int) -> void:
	item_uses += 1
	var e := {
		"type": "item", "user": s, "item": id, "stolen_from": victim, "chamber": chamber(),
		"health": health[s], "max_health": max_health, "phone_index": -1, "phone_shell": "",
		"next_socket": next(s), "next_after": next(s, true), "moonshine_delta": 0, "moonshine_good": false,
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
	send(add_to_item(e))
	match id:
		SMOKES, Items.ROUND_ON_THE_HOUSE: health[s] = mini(health[s] + 1, max_health)
		Items.MOONSHINE: health[s] += int(e.moonshine_delta)
		Items.LIQUID_COURAGE: courage[s] = true
		REMOTE: clockwise = not clockwise
		JAMMER:
			var targets := jammable(s)
			var t: int = targets[rng.randi_range(0, targets.size() - 1)]
			jammed[t] = false
			send({"type": "jam", "user": s, "target": t})
	used(id)


## The shell an item is about.
func chamber() -> String:
	return shells[0]


## What a mutation adds to the event.
func add_to_item(e: Dictionary) -> Dictionary:
	return e


## What the item did to the gun.
func used(_id: int) -> void:
	pass


# --- Turns ------------------------------------------------------------------------------------------------------

func alive() -> Array:
	return health.keys().filter(func(s): return health[s] > 0)


## Who's after this one. `turned`: once the remote's been used.
func next(s: int, turned := false) -> int:
	var n := health.size()
	for i in range(1, n + 1):
		var o := posmod(s + (i if clockwise != turned else -i), n)
		if health[o] > 0:
			return o
	return s


## Do they have to sit this turn out?
func sits_out(s: int) -> bool:
	if jammed.has(s) and not jammed[s]:
		jammed[s] = true
		return true
	jammed.erase(s)
	return false


func shuffle_shells() -> void:
	for i in range(shells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := shells[i]
		shells[i] = shells[j]
		shells[j] = t


# --- The tab ------------------------------------------------------------------------------------------------------

func send(event: Dictionary) -> void:
	for call in referee.handle(event):
		if call.rule != "closing_time":
			calls[call.rule] = int(calls.get(call.rule, 0)) + 1
		for d in call.drinks:
			_pour(d.socket, call.rule, d.kind, d.count)
		if not call.handout.is_empty():
			# Handed to one of the others, whoever they fancy.
			var others := sips.keys().filter(func(o): return o != call.subject)
			_pour(others[rng.randi_range(0, others.size() - 1)], call.rule, call.handout.kind, call.handout.count)


func _pour(s: int, rule: String, kind: String, count: int) -> void:
	var all: Array = by_rule.get(rule, [0, 0])
	if kind == Drinks.SHOT:
		shots[s] = shots.get(s, 0) + count
		by_rule[rule] = [all[0], all[1] + count]
	else:
		var n := SIPS_PER_DRINK if kind in [Drinks.CHUG, Drinks.FINISH] else count
		sips[s] += n
		by_rule[rule] = [all[0] + n, all[1]]
