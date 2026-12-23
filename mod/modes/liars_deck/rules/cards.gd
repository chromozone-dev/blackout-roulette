## The cards in the deck, and what counts for what. Pure logic.
extends RefCounted

const UNKNOWN := 0 # nobody here knows which one it is
const ACE := 1
const KING := 2
const QUEEN := 3
const JOKER := 4   # wild: counts as whatever's asked for
const CHAOS := 5   # neither true nor a lie. Called, everyone picks someone and they all fire at once
const MASTER := 6  # neither true nor a lie. Called, whoever played it picks who to shoot at

## What a hand can be about. The others never are.
const RANKS := [ACE, KING, QUEEN]
## Only ever played on their own.
const ALONE := [CHAOS, MASTER]
const NAMES := {UNKNOWN: "blank", ACE: "ace", KING: "king", QUEEN: "queen", JOKER: "joker", CHAOS: "chaos", MASTER: "master"}

const OF_EACH := 6
const JOKERS := 2
const EACH := 5     # dealt to everyone
const MOST := 3     # played in one go

const NUMBERS := ["NO", "ONE", "TWO", "THREE"]


## All of them, in order. Four hands leave two over that nobody sees: you can't count on every card being out there.
static func deck() -> Array[int]:
	var out: Array[int] = []
	for rank in RANKS:
		for i in OF_EACH:
			out.append(rank)
	for i in JOKERS:
		out.append(JOKER)
	out.append_array(ALONE)
	return out


static func counts(card: int, rank: int) -> bool:
	return card == rank or card == JOKER


static func matching(cards: Array, rank: int) -> int:
	return cards.filter(func(c): return counts(c, rank)).size()


static func title(card: int, many := 1) -> String:
	return String(NAMES[card]).to_upper() + ("" if many == 1 else "S")


## What someone says who plays this many: "TWO KINGS".
static func claim(count: int, rank: int) -> String:
	return "%s %s" % [NUMBERS[count], title(rank, count)]
