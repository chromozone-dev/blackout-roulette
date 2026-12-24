## Someone to play against: for bot matches and tools/liars_dice_sim.gd. It gets what a player gets
## (round.gd's told()) and nothing else, so it can't cheat. Pure logic.
##
## For everything it could do it guesses the chance of losing the hand that way, and does what's safest:
## calling loses if the bid is true; a bid loses if someone calls it and it isn't. It believes people a
## little: whoever bids fives probably has some. Bluffing is playing as if it had better dice than it does.
extends RefCounted

const Bids = preload("bids.gd")
const Hand = preload("hand.gd")
const Odds = preload("odds.gd")
const Stakes = preload("stakes.gd")

## bluff: how often it pretends. trust: how much it believes that people have what they bid (0 to 1). mood: how far
## off its guesses can be, or it would do the same every time.
const STYLES := {
	"careful": {"bluff": 0.08, "trust": 0.7, "mood": 0.08},
	"normal": {"bluff": 0.2, "trust": 0.4, "mood": 0.14},
	"reckless": {"bluff": 0.4, "trust": 0.2, "mood": 0.22},
}
## How many of someone's dice count for what they've bid, if you take their word for it.
const HAS_IT := 0.5
## A bid that nobody calls can still come back around to a worse one. How bad that is, next to losing now.
const COMES_BACK := 0.2

var style: Dictionary
var rng: RandomNumberGenerator


func _init(style_name: String, dice_rng: RandomNumberGenerator) -> void:
	style = STYLES[style_name]
	rng = dice_rng


## What it does on its turn, for round.gd's play().
func move(told: Dictionary) -> Dictionary:
	return weigh(told).move


## That, and how likely it thinks it is to lose the hand with it: {move, risk}.
func weigh(told: Dictionary) -> Dictionary:
	var on_table := 0
	var others := -1
	for s in told.dice:
		on_table += told.dice[s]
		others += int(told.dice[s] > 0)
	var standing: Dictionary = {} if told.bids.is_empty() else told.bids[-1]
	var claims := _claims(told)
	var best := {}
	var risk := INF
	if not standing.is_empty():
		var unseen := _unseen(standing.face, claims, on_table - told.mine.size())
		var needed: int = standing.count - Bids.matching(told.mine, standing.face)
		best = {"move": Hand.LIAR}
		risk = _at(Odds.at_least(unseen), needed) + rng.randf_range(-1.0, 1.0) * style.mood
		if told.rules.spot_on != Stakes.OFF:
			# Being right is worth as much as being wrong costs.
			var spot_on := 1.0 - 2.0 * (unseen[needed] if needed >= 0 and needed < unseen.size() else 0.0)
			if spot_on < risk:
				best = {"move": Hand.SPOT_ON}
				risk = spot_on
	var pretend := _pretend(told.mine)
	# Most faces have the same odds, so they're only worked out once.
	var looks_like := {}
	var odds_of := {}
	for face in Bids.FACES:
		var from := Bids.least(face, standing, on_table)
		if from == 0:
			continue
		var p := Odds.per_die(face)
		if not looks_like.has(p):
			looks_like[p] = Odds.at_least(Odds.spread(on_table, p))
		var kind := [p, claims.get(face, 0)]
		if not odds_of.has(kind):
			odds_of[kind] = Odds.at_least(_unseen(face, claims, on_table - told.mine.size()))
		var looks: Array[float] = looks_like[p]
		var true_to_me: Array[float] = odds_of[kind]
		var have := Bids.matching(pretend, face)
		for count in range(from, on_table + 1):
			var believed := looks[count]
			var called := called_at(believed)
			var bad: float = called * (1.0 - _at(true_to_me, count - have)) \
				+ (1.0 - called) * COMES_BACK * pow(believed, others) + rng.randf() * style.mood * 0.5
			if bad < risk:
				risk = bad
				best = {"move": Hand.BID, "count": count, "face": face}
			if called >= 1.0:
				break # higher only gets worse
	return {"move": best, "risk": risk}


## How likely the next player is to call a bid that looks this likely from outside.
static func called_at(believed: float) -> float:
	return clampf(1.0 - 1.5 * believed, 0.0, 1.0)


## face -> how many dice the others who've bid it have. Their own word against them: only this hand's.
func _claims(told: Dictionary) -> Dictionary:
	var said := {}
	for b in told.bids:
		if b.player != told.you:
			said[b.player] = b.face # the last thing they said is the best guess
	var out := {}
	for s in said:
		out[said[s]] = out.get(said[s], 0) + told.dice[s]
	return out


## The spread of how many of the others' dice count for this face, if it half believes those who've bid it.
func _unseen(face: int, claims: Dictionary, unseen: int) -> Array[float]:
	var claimed: int = claims.get(face, 0)
	var p := Odds.per_die(face)
	var plain := Odds.spread(unseen - claimed, p)
	return plain if claimed == 0 else Odds.together(plain, Odds.spread(claimed, lerpf(p, maxf(p, HAS_IT), style.trust)))


## Its own dice, or, when it's bluffing, with one more of something than it has.
func _pretend(mine: Array) -> Array:
	if rng.randf() >= style.bluff:
		return mine
	var out := mine.duplicate()
	var face := rng.randi_range(2, Bids.SIDES)
	for i in out.size():
		if out[i] != face and out[i] != Bids.ONES:
			out[i] = face
			break # one made-up die does better than two, against each other
	return out


## The chance of needing this many more.
static func _at(at_least: Array[float], needed: int) -> float:
	if needed <= 0:
		return 1.0
	return at_least[needed] if needed < at_least.size() else 0.0
