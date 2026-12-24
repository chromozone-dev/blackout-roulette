## Liar's Dice for tools/balance_sim.gd and tools/liars_dice_items_sim.gd: the gamemode's own rounds, played by its own bots,
## with what the briefcase would give them. A "load" is a hand, or the next one who has to pay for one.
extends "table.gd"

const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Bot = preload("res://mod/modes/liars_dice/rules/item_bot.gd")
const Own = preload("res://mod/modes/liars_dice/items/catalog.gd")
const Round = preload("res://mod/modes/liars_dice/rules/item_round.gd")
const Adapter = preload("res://mod/mutations/last_call/liars_dice/adapter.gd")
const Referee = preload("res://mod/mutations/last_call/liars_dice/referee.gd")
const Rules = preload("res://mod/mutations/last_call/liars_dice/rulebook.gd")

## Seconds. An item: picking it, its act (4 to 6 seconds), and thinking about what it told you.
const A_BID := 8.0
const A_HAND := 20.0
const AN_ITEM := 8.0
const A_BRIEFCASE := 7.0 # everyone's at the same time
## The preset for a match without Last Call.
const DRY := "dry"


class Nobody:
	extends RefCounted
	func set_players(_sockets: Array) -> void: pass
	func handle(_event: Dictionary) -> Array: return []


## For the other tool: how many items before each hand, and only these dealt, and only to this one.
var plan: Array = Mode.NEEDS.items
var kinds := []
var only := -1
## What happened, over the whole run. used: {item id: how many}, wins: {socket: how many}.
var seen := {}

var _round: Round
var _bots := []
var _style := ""
var _dry := false
var _target := -1     # what the bot wants to use it on
var _with_item := false


func title() -> String:
	return "LIAR'S DICE"


func charges() -> int:
	return Mode.CHARGES[4]


func more_charges() -> int:
	return 3


func usual(players: int) -> int:
	return Mode.CHARGES[players]


func make_referee(preset: String):
	return Nobody.new() if _dry else Referee.new(Rules.new().preset(preset))


func tempo(rounds: int) -> String:
	var per := float(rounds)
	return "%.1f minutes, %.1f hands, %.1f bids and %.1f items used a round" % [seen.seconds / 60.0 / per, seen.hands / per, seen.bids / per, item_uses / per]


func left_out(_players: int) -> Array:
	var out: Array = Mode.NEEDS.without + (Items.ORDER.map(func(k): return Items.CATALOG[k].id) if _dry else Adapter.NEEDS.without) \
		+ ([REMOTE] if alive().size() < 3 else [])
	return out if kinds.is_empty() else out + limits().keys().filter(func(id): return not id in kinds)


func limits() -> Dictionary:
	var out := super().duplicate()
	for item in Own.CATALOG:
		out[item.id] = [item.per_player, item.on_table]
	return out


func supplies() -> Array:
	return [Mode.NEEDS.supply] + ([] if _dry else [Adapter.NEEDS.supply])


func run(preset: String, players: int, with_charges: int, style_name: String, rounds: int, final: bool) -> Dictionary:
	_style = style_name
	_dry = preset == DRY
	return super(preset, players, with_charges, style_name, rounds, final)


func begin_run() -> void:
	seen = {"seconds": 0.0, "hands": 0, "bids": 0, "liar": 0, "right": 0, "first": 0, "first_right": 0, "after": 0, "after_right": 0,
		"comeback": 0, "used": {}, "wins": {}, "worst": 0.0}


func play_load(players: int, turn: int, final: bool) -> int:
	if round_load == 0:
		_round = Round.new(range(players), max_health, {}, rng, turn)
		_bots = range(players).map(func(_s): return Bot.new(_style, rng))
		seen["first_loser"] = -1
	# The first grab of a round comes on top of the four that repeat.
	var amount := int(plan[maxi(round_load - 1, 0) % 4])
	if amount > 0:
		deal(amount, players)
		seen.seconds += A_BRIEFCASE
	shells.assign(["live"])
	send({"type": "load", "lives": 1, "blanks": 0, "round_index": 0, "final_round": final})
	_round.put_right(health)
	send(_round.shake().events[0])
	seen.hands += 1
	seen.seconds += A_HAND
	var bids := 0
	while _round.is_on():
		var who := _round.turn
		_with_item = false
		use_items(who)
		_round.put_right(health)
		for e in _round.play(who, _bots[who].move(_round.told(who))).events:
			match e.type:
				"bid":
					bids += 1
					seen.seconds += A_BID
					send(e)
				"call":
					_count(e, bids)
					send(e)
					_pay(e.losers)
	seen.bids += bids
	if alive().size() == 1:
		seen.wins[alive()[0]] = seen.wins.get(alive()[0], 0) + 1
		seen.comeback += int(alive()[0] == seen.first_loser)
	return turn


func _count(call: Dictionary, bids: int) -> void:
	seen.liar += int(call.call == "liar")
	seen.right += int(call.right)
	if bids == 1:
		seen.first += 1
		seen.first_right += int(call.right)
		seen.after += int(_with_item)
		seen.after_right += int(_with_item and call.right)


## Each is a load of its own, with no briefcase in between.
func _pay(losers: Array) -> void:
	round_load += losers.size() - 1
	for s in losers:
		if alive().size() < 2:
			return
		var saved := courage.has(s)
		courage.erase(s)
		if not saved:
			health[s] -= 1
			if seen.first_loser < 0:
				seen.first_loser = s
		send({"type": "shot", "shooter": s, "target": s, "shell": "live", "sawed": false, "saved": saved,
			"damage": 0 if saved else 1, "target_health_after": health[s]})


func _grab(s: int, players: int) -> void:
	if only < 0 or s == only:
		super(s, players)


# --- Items -------------------------------------------------------------------------------------------------------

func wants(s: int, bag: Array) -> int:
	_round.put_right(health)
	var hurt: bool = health[s] < max_health
	for id in [SMOKES, Items.ROUND_ON_THE_HOUSE]:
		if hurt and bag.has(id):
			return id
	if hurt and bag.has(Items.MOONSHINE) and itch():
		return Items.MOONSHINE
	if bag.has(Items.LIQUID_COURAGE) and not courage.has(s) and itch():
		return Items.LIQUID_COURAGE
	var pick: Dictionary = _bots[s].item(_round.told(s), bag)
	if not pick.is_empty():
		_target = pick.target
		return pick.item
	if bag.has(ADRENALINE) and itch(0.5) and not steal(s).is_empty():
		_target = -1
		return ADRENALINE
	if bag.has(REMOTE) and itch(0.3):
		return REMOTE
	if bag.size() >= 5 and not itch() and unwanted(s, bag) >= 0: # hands full
		return POUR
	return -1


func loot(s: int) -> Array:
	return [SMOKES, Items.ROUND_ON_THE_HOUSE] + Own.ids().filter(func(id): return not _open_to(id, s).is_empty())


func _open_to(id: int, s: int) -> Array:
	var told: Dictionary = _round.told(s)
	return Own.open_to(id, s, told.dice, {} if told.bids.is_empty() else told.bids[-1])


func _item(s: int, id: int, victim: int) -> void:
	seen.used[id] = seen.used.get(id, 0) + 1
	seen.seconds += AN_ITEM
	super(s, id, victim)


func used(id: int) -> void:
	if id == REMOTE:
		_round.turn_back()
	if not id in Own.ids():
		return
	var open := _open_to(id, _round.turn)
	if not _target in open: # it's a stolen one
		_target = open[rng.randi_range(0, open.size() - 1)]
	send(_round.use(_round.turn, id, _target).events[0])
	_with_item = true
