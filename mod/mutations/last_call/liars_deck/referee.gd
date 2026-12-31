## Last Call in Liar's Deck: the pot, one call about the cards once they're turned over, and what the guns did.
## Shots that go off together are judged together, after the last one: one card for all who are out. Until then nothing says
## how any of them went. The events are in modes/liars_deck/rules/round.gd, and gun_adapter.gd has the shots.
extends "../referee.gd"

const Rules = preload("rulebook.gd")
const Pot = preload("pot.gd")
const Cards = preload("../../../modes/liars_deck/rules/cards.gd")
const Hand = preload("../../../modes/liars_deck/rules/hand.gd")

## Lie Detector: liars caught in a round.
const LIARS := 2
## Most Wanted: guns on one player.
const GUNS := 2

var pot := Pot.new()
var _caught := {}        # socket -> how many liars they've caught this round, since Lie Detector last called it
var _verdict := ""       # of this hand
var _shots: Array = []   # the ones going off now, as round.gd has them
var _fired := 0          # how many of those have
var _hit: Array = []     # who lost a charge to them
var _dead: Array = []    # and who their last


func _init(rules: Dictionary = {}, tuning: Dictionary = {}) -> void:
	super(Rules.new(), rules, tuning)


func handle(event: Dictionary) -> Array[Dictionary]:
	var plays := pot.inside
	var due := pot.count(config[Pot.RULE])
	pot.hear(event, config)
	match event.get("type", ""):
		"load": return _on_round(event)
		"hand", "round_won": return _settle() # someone may have left before their shot
		"left":
			if event.called_off:
				_over()
		"call":
			_verdict = event.verdict
			if _verdict != Hand.MASTER: # that's settled once they've picked
				return _on_pot(plays, due, event.shooters) + _on_cards(event)
		"shots":
			_shots = event.shots
			if _verdict == Hand.MASTER:
				return _on_pot(plays, due, [_shots[0].target])
		"shot": return _on_shot(event)
	return []


func _on_new_round() -> void:
	super()
	_caught = {}
	_over()


func _over() -> void:
	_verdict = ""
	_shots = []
	_fired = 0
	_hit = []
	_dead = []


func _on_pot(plays: int, due: int, who: Array) -> Array[Dictionary]:
	if due == 0 or not _on(Pot.RULE):
		return []
	var how: String = {Hand.CHAOS: "IT'S CHAOS: EVERYONE STILL IN DRINKS THE POT", Hand.MASTER: "{subject} IS WHO THE MASTER PICKED"} \
		.get(_verdict, "{subject} HAS TO PULL")
	var call := _call(Pot.RULE, int(who[0]), "%d PLAY%s LATER, %s." % [plays, "" if plays == 1 else "S", how], who)
	for d in call.drinks:
		d.count = due
	return [call]


## One a hand at most: more cards would run into the next one.
func _on_cards(e: Dictionary) -> Array[Dictionary]:
	var caller := int(e.caller)
	var liar := int(e.player)
	if _verdict == Hand.CHAOS and _on("bar_fight"):
		return [_call("bar_fight", caller, "{subject} TURNED OVER THE CHAOS. EVERYONE DRINKS.", players)]
	if _verdict != Hand.LIE:
		return []
	_caught[caller] = int(_caught.get(caller, 0)) + 1
	if e.count > 1 and Cards.matching(e.cards, e.rank) == 0 and _on("bald_faced_lie"):
		return [_call("bald_faced_lie", liar, "{subject} SAID %s. NOT ONE OF THEM WAS." % Cards.claim(e.count, e.rank), [liar])]
	if _caught[caller] >= LIARS and _on("lie_detector"):
		var detail: String = "THAT'S %d LIARS THIS ROUND. {subject} HANDS OUT %%s." % _caught[caller]
		_caught[caller] = 0
		return [_handout("lie_detector", caller, detail)]
	return []


func _on_shot(e: Dictionary) -> Array[Dictionary]:
	var target := int(e.target)
	if e.shell == "live":
		if not target in _hit: # two at once are no worse than one
			_hit.append(target)
		if int(e.target_health_after) <= 0 and not target in _dead:
			_dead.append(target)
	_fired += 1
	if _fired < _shots.size():
		return []
	return _settle()


## All of them have gone off.
func _settle() -> Array[Dictionary]:
	if _fired == 0:
		return []
	var out := _on_hits() + _on_clicks()
	_over()
	return out


func _on_hits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _hit.is_empty():
		return out
	var dying := _rule_for_dying()
	if _verdict == Hand.CHAOS and _dead.size() == _shots.size(): # everyone who's in shoots
		if dying != "":
			out.append(_call(dying, _dead[0], "NOBODY'S LEFT. NOBODY WON. THIS ONE'S ON EVERYONE.", players))
		return out
	if not _blood_drawn:
		_blood_drawn = true
		if _on("first_blood"):
			out.append(_together("first_blood", _hit, "{subject} LOST THE FIRST CHARGE OF THE ROUND.", "%d LOST THE FIRST CHARGE OF THE ROUND TOGETHER.", _hit))
	if _dead.is_empty():
		return out
	if dying != "":
		out.append(_together(dying, _dead, "{subject} IS OUT OF CHARGES.", "%d OUT OF CHARGES AT ONCE.", _dead))
	if _on("last_rites"): # with more than one, they have each other to drink to
		out.append(_together("last_rites", _dead, "A TOAST TO {subject}.", "A TOAST TO ALL %d OF THEM.", _others(_dead[0]) if _dead.size() == 1 else players))
	return out


## One card about all of these.
func _together(id: String, who: Array, alone: String, several: String, sockets: Array) -> Dictionary:
	return _call(id, who[0], alone if who.size() == 1 else several % who.size(), sockets)


## Who came out of it.
func _on_clicks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _verdict == Hand.CHAOS:
		for s in players:
			var guns := _shots.filter(func(shot): return shot.target == s).size()
			if guns >= GUNS and not s in _dead and _on("most_wanted"):
				out.append(_handout("most_wanted", s, "{subject} HAD %d GUNS ON THEM, IS STILL HERE, AND HANDS OUT %%s." % guns))
		return out
	if _shots.is_empty() or not _hit.is_empty():
		return out
	var shot: Dictionary = _shots[0]
	if _verdict == Hand.MASTER:
		if _on("empty_threat"):
			out.append(_call("empty_threat", shot.shooter, "{subject} HAD THE MASTER, AN AUDIENCE, AND A CLICK.", [shot.shooter]))
	elif 1.0 / shot.one_in >= dials.not_today_threshold and _on("not_today"):
		out.append(_handout("not_today", shot.shooter, "ONE IN %d, AND IT CLICKED. {subject} HANDS OUT %%s." % shot.one_in))
	return out
