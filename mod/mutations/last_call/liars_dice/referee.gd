## Last Call in Liar's Dice: the pot, and one call a hand about who bluffed, who believed it and who was right.
## Spot on isn't about bluffing: being right has a rule of its own, and being wrong costs enough.
## Everything is judged once all dice are on the table, so a call never gives anything away. The events are in
## modes/liars_dice/adapter.gd.
extends "../bar/bar_referee.gd"

const Rules = preload("rulebook.gd")
const Pot = preload("pot.gd")
const Bids = preload("../../../modes/liars_dice/rules/bids.gd")
const Hand = preload("../../../modes/liars_dice/rules/hand.gd")
const Odds = preload("../../../modes/liars_dice/rules/odds.gd")
const OnTable = preload("../../../modes/liars_dice/items/catalog.gd")

## Lie Detector: liars caught in a round.
const LIARS := 2

var pot := Pot.new()
var _bids: Array[Dictionary] = [] # of this hand
var _stirred: Array[Dictionary] = [] # the ones by someone who has other dice under their cup since: nobody knows what they had
var _caught := {} # socket -> how many liars they've caught this round, since Lie Detector last called it


func _init(rules: Dictionary = {}, tuning: Dictionary = {}) -> void:
	super(Rules.new(), rules, tuning)


func handle(event: Dictionary) -> Array[Dictionary]:
	var raises := pot.inside
	var due := pot.count(config[Pot.RULE])
	pot.hear(event, config)
	match event.get("type", ""):
		"hand", "left":
			_bids.clear()
			_stirred.clear()
		"dice_item":
			if OnTable.stirs(event.item):
				_stirred.append_array(_bids.filter(func(b): return b.player == event.target))
		"bid": _bids.append(event)
		"call": return _on_pot(event, raises, due) + _on_bluff(event)
		_: return super(event)
	return []


func _on_new_round() -> void:
	super()
	_caught = {}


func _on_pot(e: Dictionary, raises: int, due: int) -> Array[Dictionary]:
	if raises == 0 or not _on(Pot.RULE):
		return []
	var everyone: bool = e.losers.size() > 1 # everyone else, that is
	var subject := int(e.caller if everyone else e.losers[0])
	var call := _call(Pot.RULE, subject, "%d RAISE%s, AND %s." % [raises, "" if raises == 1 else "S",
		"{subject} CALLED IT: EVERYONE ELSE DRINKS THEM" if everyone else "{subject} LOSES THE HAND"], e.losers)
	for d in call.drinks:
		d.count = due
	return [call]


## One a hand, the first that fits: more cards would run into the next hand.
func _on_bluff(e: Dictionary) -> Array[Dictionary]:
	var caller := int(e.caller)
	var bidder := int(e.bidder)
	var bid := Bids.words(e.count, e.face)
	if e.call == Hand.SPOT_ON:
		if e.right and _on("bullseye"):
			return [_handout("bullseye", caller, "{subject} SAID THERE ARE EXACTLY %s, AND HANDS OUT %%s." % bid)]
	elif e.right:
		_caught[caller] = int(_caught.get(caller, 0)) + 1
		if _had_none(e, e) and _on("bald_faced_lie"):
			return [_call("bald_faced_lie", bidder, "{subject} BID %s AND HAD NONE." % bid, [bidder])]
		if _caught[caller] >= LIARS and _on("lie_detector"):
			var detail: String = "THAT'S %d LIARS THIS ROUND. {subject} HANDS OUT %%s." % _caught[caller]
			_caught[caller] = 0
			return [_handout("lie_detector", caller, detail)]
	else:
		var on_table: int = e.cups.values().reduce(func(sum, cup): return sum + cup.size(), 0)
		var odds := Odds.chance(e.count, e.face, [], on_table)
		if odds < dials.long_shot_threshold and _on("long_shot"):
			return [_call("long_shot", bidder, "%s WAS A %d%% BID, AND {subject} WAS RIGHT." % [bid, maxi(roundi(odds * 100.0), 1)], _others(bidder))]
		if e.found == e.count and _on("dead_on"):
			return [_handout("dead_on", bidder, "%s, AND NOT ONE MORE. {subject} HANDS OUT %%s." % bid)]
	return _on_poker_face(e)


## The last one who bluffed and got away with it. Whoever loses the hand didn't.
func _on_poker_face(e: Dictionary) -> Array[Dictionary]:
	if not _on("poker_face"):
		return []
	for i in range(_bids.size() - 2, -1, -1): # the last bid is the one that was called
		var b := _bids[i]
		if not b.player in e.losers and _had_none(e, b):
			return [_handout("poker_face", b.player, "{subject} BID %s ON NOTHING, GOT AWAY WITH IT, AND HANDS OUT %%s." % Bids.words(b.count, b.face))]
	return []


func _on_shot(e: Dictionary) -> Array[Dictionary]:
	var out := _saved_by_courage(e)
	if not _is_hit(e):
		return out
	out.append_array(_hurt(int(e.target)))
	if int(e.get("target_health_after", 1)) <= 0:
		out.append_array(_finished(int(e.target)))
	return out


## Not a single die for it under their own cup when they bid it, as far as anyone can tell. A one is as good as the real thing.
## `bid`: the event of one, or of the call it ended in.
func _had_none(e: Dictionary, bid: Dictionary) -> bool:
	var who := int(bid.get("bidder", bid.get("player", -1)))
	if _stirred.any(func(b): return b.player == who and b.count == bid.count and b.face == bid.face):
		return false
	return Bids.matching(e.cups[who], bid.face) == 0
