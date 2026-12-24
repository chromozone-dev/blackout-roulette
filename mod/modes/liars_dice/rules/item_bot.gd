## bot.gd with items. It gets what a player gets (item_round.gd's told()) and nothing else. Pure logic.
##
## It uses one when that makes losing the hand enough less likely: for each thing it could find out or change it works
## out its best move afterwards, and compares that with the best one now. Like some people, it sometimes just uses one.
extends "bot.gd"

const Items = preload("../items/catalog.gd")

## How much less likely it has to get. With no room for another one it's less fussy.
const WORTH := 0.06
const WORTH_WHEN_FULL := 0.02
const WHIM := 0.06    # how often it uses one for no good reason, a turn
const TRIES := 8      # how many new cups it imagines
## Without its mood and its bluffs, to compare.
const CALM := {"bluff": 0.0, "mood": 0.0}


func move(told: Dictionary) -> Dictionary:
	return super(_with_what_it_saw(told))


## What to use before its move: {item, target}, or {} for nothing.
func item(told: Dictionary) -> Dictionary:
	var mine: Array = told.items.get(told.you, [])
	if mine.is_empty() or told.used:
		return {}
	var others: Array = told.dice.keys().filter(func(s): return s != told.you and told.dice[s] > 0)
	if rng.randf() < WHIM:
		return any_item(told)
	var now := risk_of(told)
	var best := {}
	var gain := WORTH_WHEN_FULL if mine.size() > 1 else WORTH
	if now <= gain:
		return {} # it can't get that much better
	var alike := {} # two others who've bid the same, with as many dice, are the same to it
	for key in mine:
		for target in others if Items.needs_target(key) else [-1]:
			var who := [key, _said(told, target), told.dice.get(target, 0), told.saw.filter(func(it): return it.player == target)]
			if not alike.has(who):
				alike[who] = now - _risk_after(told, key, target)
			var better: float = alike[who]
			if better > gain:
				gain = better
				best = {"item": key, "target": target}
	return best


## Any of them, at anyone's cup where it's allowed.
func any_item(told: Dictionary) -> Dictionary:
	var standing: Dictionary = {} if told.bids.is_empty() else told.bids[-1]
	var could := []
	for key in told.items.get(told.you, []):
		for s in told.dice.keys().filter(func(s): return s != told.you) if Items.needs_target(key) else [-1]:
			if Items.refusal(key, told.you, s, told.dice, standing) == "":
				could.append({"item": key, "target": s})
	return could[rng.randi_range(0, could.size() - 1)] if not could.is_empty() else {}


## How likely it is to lose with its best move, if it's honest with itself.
func risk_of(told: Dictionary) -> float:
	var usual := style
	style = usual.duplicate()
	style.merge(CALM, true)
	var out: float = weigh(_with_what_it_saw(told)).risk
	style = usual
	return out


func _risk_after(told: Dictionary, key: String, target: int) -> float:
	var then := told.duplicate(true)
	var risk := 0.0
	match key:
		Items.PEEPHOLE: # whatever it could see there, as likely as it thinks that is
			var said := _said(told, target)
			for value in range(1, Bids.SIDES + 1):
				then.saw = told.saw + [{"player": target, "value": value}]
				risk += _chance_of(value, said) * risk_of(then)
			return risk
		Items.RABBITS_FOOT:
			for i in TRIES:
				then.mine = told.mine.map(func(_d): return rng.randi_range(1, Bids.SIDES))
				risk += risk_of(then) / TRIES
			return risk
		Items.PLIERS:
			then.dice[target] -= 1
			if then.dice[target] < 1 or (not told.bids.is_empty() and told.bids[-1].count >= _on_table(told)):
				return 1.0
			return risk_of(then)
	return 1.0


## The last number they've bid, 0 if they haven't.
static func _said(told: Dictionary, player: int) -> int:
	var said := 0
	for b in told.bids:
		if b.player == player:
			said = b.face
	return said


## That one of someone's dice shows this, if they've bid `said` (0: nothing yet).
func _chance_of(value: int, said: int) -> float:
	if said == 0:
		return 1.0 / Bids.SIDES
	var p := Odds.per_die(said)
	var has_it := lerpf(p, maxf(p, HAS_IT), style.trust)
	var counts := [said] if said == Bids.ONES else [said, Bids.ONES]
	return has_it / counts.size() if value in counts else (1.0 - has_it) / (Bids.SIDES - counts.size())


static func _on_table(told: Dictionary) -> int:
	return told.dice.values().reduce(func(sum, n): return sum + n, 0)


## A die it has seen is as good as one of its own: it counts them together.
static func _with_what_it_saw(told: Dictionary) -> Dictionary:
	if told.saw.is_empty():
		return told
	var out := told.duplicate(true)
	for it in told.saw:
		if out.dice.get(it.player, 0) > 0:
			out.dice[it.player] -= 1
			out.dice[told.you] += 1
			out.mine.append(it.value)
	return out
