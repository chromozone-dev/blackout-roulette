## Turns what happens in a gamemode into drink calls. Runs on the host only; the host sends the calls
## to everyone. Each gamemode Last Call supports has its own: <gamemode>/referee.gd extends this with
## handle(). Pure logic, no game nodes, so it's unit-tested.
##
## A call: {rule, title, subject, detail, drinks: [{socket, kind, count}], handout: {kind, count}}
## `detail` may contain {subject}; the card swaps in the player's name.
extends RefCounted

const Drinks = preload("drinks.gd")
const Rulebook = preload("rulebook.gd")

var book: Rulebook
var config: Dictionary
var dials: Dictionary
## Every socket at the table, eliminated players included (they're still drinking).
var players: Array[int] = []
var final_round := false   # of more than one
var last_round := false    # also if it's the only one
var round_index := -1
var _blood_drawn := false # this round
var _scratched := {}      # socket -> true: lost a charge this round, even if it healed since


## `rules` and `tuning` (dial values): left out, they're Standard's and the defaults.
func _init(rulebook: Rulebook, rules: Dictionary = {}, tuning: Dictionary = {}) -> void:
	book = rulebook
	config = rules if not rules.is_empty() else book.preset("standard")
	for d in book.dials():
		dials[d.id] = float(tuning.get(d.id, d.default))


func set_players(sockets: Array) -> void:
	players.clear()
	for s in sockets:
		players.append(int(s))
	players.sort()


## An event of the gamemode (a Dictionary with a "type"). Returns the calls it makes.
func handle(_event: Dictionary) -> Array[Dictionary]:
	return []


# --- For the gamemodes' referees ---------------------------------------------------------------------

func _on(id: String) -> bool:
	return config.has(id) and bool(config[id].enabled)


## The count after Closing Time.
func _count(id: String) -> int:
	var c: Dictionary = config[id]
	var n := int(c.count)
	if final_round and _on(Rulebook.MULTIPLIER) and c.kind in [Drinks.SIP, Drinks.WATER]:
		n *= int(config[Rulebook.MULTIPLIER].count)
	return n


func _others(socket: int) -> Array[int]:
	var out: Array[int] = []
	for s in players:
		if s != socket:
			out.append(s)
	return out


## A call where the subject names who drinks out loud (not on the tab). `detail` has a %s for
## the drinks.
func _handout(id: String, subject: int, detail: String) -> Dictionary:
	var c := _call(id, subject, detail % Drinks.label(config[id].kind, _count(id)), [])
	c.handout = {"kind": config[id].kind, "count": _count(id)}
	return c


func _call(id: String, subject: int, detail: String, sockets: Array) -> Dictionary:
	var drinks: Array = []
	for s in sockets:
		drinks.append({"socket": int(s), "kind": config[id].kind, "count": _count(id)})
	return {
		"rule": id,
		"title": book.info(id).title,
		"subject": subject,
		"detail": detail,
		"drinks": drinks,
		"handout": {},
	}


# --- Rounds and charges (rulebook.gd's COMMON) ---------------------------------------------------------

## A load. Is it the first of a new round?
func _on_round(e: Dictionary) -> Array[Dictionary]:
	var idx := int(e.get("round_index", 0))
	if idx == round_index:
		return []
	round_index = idx
	final_round = bool(e.get("final_round", false))
	last_round = bool(e.get("last_round", final_round))
	_on_new_round()
	if not final_round or not _on(Rulebook.MULTIPLIER):
		return []
	return [_call(Rulebook.MULTIPLIER, -1, "FINAL ROUND. EVERY SIP COUNTS x%d." % int(config[Rulebook.MULTIPLIER].count), [])]


func _on_new_round() -> void:
	_scratched = {}
	_blood_drawn = false


## They lost a charge. `named`: another call says so already.
func _hurt(target: int, named := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_scratched[target] = true
	if not _blood_drawn:
		_blood_drawn = true
		if _on("first_blood"):
			out.append(_call("first_blood", target, "{subject} LOST THE FIRST CHARGE OF THE ROUND.", [target]))
	if not named and _on("took_a_live"):
		out.append(_call("took_a_live", target, "{subject} TOOK A LIVE ROUND.", [target]))
	return out


## They lost their last one.
func _finished(target: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rule := _rule_for_dying()
	if rule != "":
		out.append(_call(rule, target, "{subject} IS OUT OF CHARGES.", [target]))
	if _on("last_rites"):
		out.append(_call("last_rites", target, "A TOAST TO {subject}.", _others(target)))
	return out


## Which one it is, or "" if it's free.
func _rule_for_dying() -> String:
	if last_round and _on(Rulebook.LAST_ORDERS):
		return Rulebook.LAST_ORDERS
	return Rulebook.FLATLINE if _on(Rulebook.FLATLINE) else ""


func _on_round_won(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var winner := int(e.winner)
	if winner < 0:
		return out
	var health := int(e.health)
	if health >= int(e.max_health) and not _scratched.has(winner) and _on("clean_sweep"):
		out.append(_call("clean_sweep", winner, "{subject} WON THE ROUND WITHOUT A SCRATCH.", _others(winner)))
	elif health == 1 and _on("by_a_thread"):
		out.append(_handout("by_a_thread", winner, "{subject} WON ON THEIR LAST CHARGE AND HANDS OUT %s."))
	return out
