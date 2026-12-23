## Bids: what may be bid, what beats what, and how many dice bear one out. A bid is {count, face}: "there
## are at least this many of these on the table, everyone's together". Pure logic.
##
## Ones are wild: they count as whatever's bid. That makes a bid on ones themselves twice as hard to
## have, so (the usual Perudo rules):
## - no hand opens with ones;
## - from a face to ones: at least half as many, rounded up. Seven fives, then four ones;
## - from ones back to a face: at least twice as many and one more. Four ones, then nine of anything.
## Otherwise it takes more dice of any face, or as many of a higher face.
##
## Together that puts every bid in one single row, each beating all the ones before it: so many ones come
## right after twice as many sixes. Bids only ever go up, so a hand always ends.
extends RefCounted

const ONES := 1
const SIDES := 6
## The faces, lowest first. Ones beat as many sixes, so they come last.
const FACES := [2, 3, 4, 5, 6, ONES]

const NUMBERS := ["NO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE",
	"THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN", "SEVENTEEN", "EIGHTEEN", "NINETEEN", "TWENTY"]
const NAMES := {ONES: "ONE", 2: "TWO", 3: "THREE", 4: "FOUR", 5: "FIVE", 6: "SIX"}

const NOT_A_BID := "That isn't a bid."
const NO_ONES_YET := "You can't open with ones."
const TOO_MANY := "There aren't that many dice on the table."
const TOO_LOW := "Bid more dice, or as many of a higher number."
const TOO_FEW_ONES := "Going to ones takes at least half as many."
const NOT_DOUBLE := "After ones it takes twice as many, and one more."


## Why this can't be bid now, or "" if it can. `standing` is the bid to beat ({} to open), `on_table` how many dice
## everyone has together. The count and face may be anything: they come from other people's machines.
static func refusal(count, face, standing: Dictionary, on_table: int) -> String:
	if typeof(count) != TYPE_INT or typeof(face) != TYPE_INT or count < 1 or not face in FACES:
		return NOT_A_BID
	if face == ONES and standing.is_empty():
		return NO_ONES_YET
	if count > on_table:
		return TOO_MANY
	if standing.is_empty() or place(count, face) > place(standing.count, standing.face):
		return ""
	if (face == ONES) == (standing.face == ONES):
		return TOO_LOW
	return TOO_FEW_ONES if face == ONES else NOT_DOUBLE


## "4 FIVES"
static func words(count: int, face: int) -> String:
	return "%d %s%s" % [count, NAMES[face], "" if count == 1 else "ES" if face == 6 else "S"]


## The same out loud: "FOUR FIVES."
static func spoken(count: int, face: int) -> String:
	return "%s%s." % [NUMBERS[count] if count < NUMBERS.size() else str(count), words(count, face).trim_prefix(str(count))]


## Where a bid comes in the row. The higher one beats the lower one.
static func place(count: int, face: int) -> int:
	return count * 20 + 7 if face == ONES else count * 10 + face


## The fewest of this face that can be bid now, 0 if none can. Any more than that is fine too, up to all the dice on
## the table: that's all a menu needs.
static func least(face: int, standing: Dictionary, on_table: int) -> int:
	if standing.is_empty():
		return 0 if face == ONES else 1
	var to_beat := place(standing.count, standing.face)
	var count := (to_beat - 7) / 20 + 1 if face == ONES else (to_beat - face) / 10 + 1
	return count if count <= on_table else 0


## Every bid that can be made now, lowest first.
static func open(standing: Dictionary, on_table: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for face in FACES:
		var from := least(face, standing, on_table)
		if from > 0:
			for count in range(from, on_table + 1):
				out.append({"count": count, "face": face})
	out.sort_custom(func(a, b): return place(a.count, a.face) < place(b.count, b.face))
	return out


## How many of these dice count for a bid on `face`.
static func matching(dice: Array, face: int) -> int:
	return dice.count(face) + (0 if face == ONES else dice.count(ONES))
