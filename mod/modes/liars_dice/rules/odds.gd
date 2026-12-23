## The odds of a bid, for someone who knows their own dice and nothing about the others'. Each of those
## counts for a bid on a face one time in three (itself, or a one), and on ones one time in six. Pure logic.
extends RefCounted

const Bids = preload("bids.gd")


## The chance that one unseen die counts for a bid on this face.
static func per_die(face: int) -> float:
	return 1.0 / Bids.SIDES if face == Bids.ONES else 2.0 / Bids.SIDES


## The chance that a bid is true. `mine`: your dice ([] for how it looks to someone watching), `on_table`: how many
## there are altogether, yours too.
static func chance(count: int, face: int, mine: Array, on_table: int) -> float:
	var needed := count - Bids.matching(mine, face)
	var unseen := on_table - mine.size()
	if needed <= 0:
		return 1.0
	return at_least(spread(unseen, per_die(face)))[needed] if needed <= unseen else 0.0


## The chance that there are exactly that many: for spot on.
static func exactly(count: int, face: int, mine: Array, on_table: int) -> float:
	var needed := count - Bids.matching(mine, face)
	var unseen := on_table - mine.size()
	return spread(unseen, per_die(face))[needed] if needed >= 0 and needed <= unseen else 0.0


## [the chance that none of `n` dice count, that one does, two, ...], if each does with chance `p` (below 1).
static func spread(n: int, p: float) -> Array[float]:
	var out: Array[float] = [pow(1.0 - p, n)]
	for k in n:
		out.append(out[k] * float(n - k) / float(k + 1) * p / (1.0 - p))
	return out


## The same for two groups of dice together.
static func together(a: Array[float], b: Array[float]) -> Array[float]:
	var out: Array[float] = []
	out.resize(a.size() + b.size() - 1)
	out.fill(0.0)
	for i in a.size():
		for j in b.size():
			out[i + j] += a[i] * b[j]
	return out


## From "exactly this many" to "at least this many".
static func at_least(of: Array[float]) -> Array[float]:
	var out := of.duplicate()
	for i in range(out.size() - 2, -1, -1):
		out[i] += out[i + 1]
	return out
