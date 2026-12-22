## The bar tab: what each player has been told to drink this match. Every client keeps its own
## from the calls the host sends, so they all agree.
extends RefCounted

const Drinks = preload("drinks.gd")

## socket -> {kind: total}
var totals := {}
## socket -> number of calls they've been named in (handouts excluded)
var calls := {}


func clear() -> void:
	totals = {}
	calls = {}


func add_call(call: Dictionary) -> void:
	for d in call.get("drinks", []):
		var s := int(d.socket)
		if not totals.has(s):
			totals[s] = {}
			calls[s] = 0
		var t: Dictionary = totals[s]
		t[d.kind] = int(t.get(d.kind, 0)) + int(d.count)
		calls[s] = int(calls[s]) + 1


func total(socket: int, kind: String) -> int:
	return int((totals.get(socket, {}) as Dictionary).get(kind, 0))


## "3 SIPS, SHOT, CHUG" for one player, or "" if they're clean.
func summary(socket: int) -> String:
	var parts: Array[String] = []
	for kind in Drinks.KINDS:
		var n := total(socket, kind)
		if n > 0:
			if kind in Drinks.COUNTED:
				parts.append(Drinks.label(kind, n))
			else:
				parts.append(Drinks.label(kind, 1) + ("" if n == 1 else " x%d" % n))
	return ", ".join(parts)


## Sockets ordered by how much they drank (calls named in, then sips), most first.
func ranking(sockets: Array) -> Array:
	var out := sockets.duplicate()
	out.sort_custom(func(a, b):
		var ca := int(calls.get(a, 0))
		var cb := int(calls.get(b, 0))
		if ca != cb:
			return ca > cb
		return total(a, Drinks.SIP) > total(b, Drinks.SIP))
	return out
