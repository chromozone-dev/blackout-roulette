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
var final_round := false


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
