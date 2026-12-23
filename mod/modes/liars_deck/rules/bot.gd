## Someone to play against: for bot matches and tools/liars_deck_sim.gd. It gets what a player gets (round.gd's told())
## and nothing else, so it can't cheat. Pure logic.
##
## For everything it could do it guesses the chance of ending up with a gun to its head that way, and does what's safest.
extends RefCounted

const Cards = preload("cards.gd")
const Hand = preload("hand.gd")
const Round = preload("round.gd")

## trust: how much it takes people at their word (0 to 1). nerve: how unlikely it thinks it is that a lie gets called.
## mood: how far off its guesses can be, or it would do the same every time.
const STYLES := {
	"careful": {"trust": 0.3, "nerve": 0.0, "mood": 0.08},
	"normal": {"trust": 0.2, "nerve": 0.25, "mood": 0.12},
	"reckless": {"trust": 0.08, "nerve": 0.5, "mood": 0.2},
}
const ALL := Cards.OF_EACH + Cards.JOKERS # that count for a rank
const LEFT_LYING := 0.05                  # what every card costs that will still have to be lied about

var style: Dictionary
var rng: RandomNumberGenerator


func _init(style_name: String, own_rng: RandomNumberGenerator) -> void:
	style = STYLES[style_name]
	rng = own_rng


## What it does on its turn, or when it has a shot, for round.gd's play().
func move(told: Dictionary) -> Dictionary:
	if told.you in told.aiming:
		return {"move": Round.AIM, "at": _pick(told)}
	var best := {}
	var risk := INF
	if not told.plays.is_empty():
		if told.cards.keys().all(func(s): return s == told.you or told.cards[s] == 0):
			return {"move": Hand.LIAR}
		best = {"move": Hand.LIAR}
		risk = _believes(told) + _whim()
	for which in _plays(told.mine, told.rank):
		var bad := _dares(told, which) + _whim()
		if bad < risk:
			risk = bad
			best = {"move": Hand.PLAY, "cards": which}
	return best


## How likely it thinks the last play is true.
func _believes(told: Dictionary) -> float:
	var last: Dictionary = told.plays[-1]
	var there: int = ALL - Cards.matching(told.mine, told.rank)
	var unseen: int = Cards.deck().size() - told.mine.size()
	var p := 1.0
	for i in last.count: # if they'd just taken some cards
		p *= clampf(float(there - i) / (unseen - i), 0.0, 1.0)
	var claimed: int = told.plays.reduce(func(sum, e): return sum + (e.count if e.player != told.you else 0), 0)
	return lerpf(p, 1.0, style.trust) * minf(1.0, pow(float(there) / claimed, 1.5))


## How likely this play is to cost it, now or later.
func _dares(told: Dictionary, which: Array) -> float:
	var cards := which.map(func(i): return told.mine[i])
	var claimed: int = told.plays.reduce(func(sum, e): return sum + e.count, 0) + cards.size()
	var called := clampf((0.3 + 0.17 * (cards.size() - 1) + 0.08 * maxi(0, claimed - 5)) * (1.0 - style.nerve), 0.05, 1.0)
	var rest := range(told.mine.size()).filter(func(i): return not i in which).map(func(i): return told.mine[i])
	var later: float = LEFT_LYING * (rest.size() - Cards.matching(rest, told.rank))
	match Hand.verdict(cards, told.rank):
		Hand.LIE: return called + later
		Hand.CHAOS: return called * 0.3 + later
		Hand.MASTER: return -called * 0.2 + later
	return later + 0.03 * cards.size() # what's true will be needed


## One way to play every number of true cards, and of others: which of them doesn't matter.
static func _plays(mine: Array, rank: int) -> Array:
	var all := range(mine.size())
	var alone := all.filter(func(i): return mine[i] in Cards.ALONE)
	var good := all.filter(func(i): return Cards.counts(mine[i], rank))
	var bad := all.filter(func(i): return not i in alone and not i in good)
	var out := alone.map(func(i): return [i])
	for kind in [good, bad]:
		for n in range(1, mini(kind.size(), Cards.MOST) + 1):
			out.append(kind.slice(0, n))
	if not good.is_empty() and not bad.is_empty():
		out.append([good[0], bad[0]])
	return out


## Whoever called, usually: that hurt.
func _pick(told: Dictionary) -> int:
	var others: Array = told.cards.keys().filter(func(s): return s != told.you)
	var next: Array = others.filter(func(s): return s == told.starter)
	return next[0] if not next.is_empty() and rng.randf() < 0.5 else others[rng.randi_range(0, others.size() - 1)]


func _whim() -> float:
	return rng.randf_range(-1.0, 1.0) * style.mood
