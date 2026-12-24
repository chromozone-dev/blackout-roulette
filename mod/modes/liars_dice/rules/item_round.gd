## A round with items (../items/catalog.gd): the one the gamemode plays. round.gd is the same without them. Pure logic, and
## only the host has one.
##
##   var round := ItemRound.new([0, 1, 2, 3], 2, {}, rng)
##   round.hand_out()                      # before every hand; it knows who gets one
##   round.shake()
##   round.play(0, {"move": "item", "item": "peephole", "target": 2}) # before their real move, once a turn
##   round.play(0, {"move": "liar"})
##
## Using one gives {why, events, secrets} like round.gd's {why, events}. `secrets` is {socket: what only they may hear}:
## {"saw": {player, value}} or {"mine": their dice now}. Send each to that player alone; events go to everyone:
##   given   {given: {socket: [keys]}, items: {socket: [keys]}: what everyone has in front of them now}
##   item    {player, item, target: whose cup (their own for the foot), dice: {socket: how many are under it now},
##            items: {socket: [keys]}}. Never which die it was: a cup is sorted, so that alone would say something.
extends "round.gd"

const Items = preload("../items/catalog.gd")

const ITEM := "item" # a move

## Who gets one, and when. "start": everyone, this many before the first hand. "every": everyone gets one again before every
## so many hands, 0 for never. "loser": whoever has just lost a charge gets this many.
const USUAL_HANDOUT := {"start": 1, "every": 0, "loser": 1}
const MOST := 2 # in front of one player, and never two the same

const NOT_YOURS := "You don't have that."
const ONE_A_TURN := "One item a turn."

var handout: Dictionary = USUAL_HANDOUT.duplicate()
var kinds: Array = Items.keys() # that are handed out
var items := {}                 # socket -> [keys], for everyone to see
var _used := false              # whoever's turn it is has used one
var _owed: Array = []           # who has lost a charge since the last time
var _saw := {}                  # SECRET: socket -> [{player, value}], in this hand


func _init(sockets: Array, charges: int, settings: Dictionary, rng: RandomNumberGenerator, starts := -1) -> void:
	super(sockets, charges, settings, rng, starts)
	for s in seats:
		items[s] = []


## Before a hand. No events if nobody gets anything.
func hand_out() -> Dictionary:
	if is_over():
		return _refused(ROUND_OVER)
	if is_on():
		return _refused(HAND_ON)
	var given := {}
	for s in in_play():
		var due: int = handout.start if number == 0 else int(handout.every > 0 and number % handout.every == 0)
		due += _owed.count(s) * handout.loser
		for i in due:
			var could := kinds.filter(func(k): return not k in items[s])
			if could.is_empty() or items[s].size() >= MOST:
				break
			var key: String = could[_rng.randi_range(0, could.size() - 1)]
			items[s].append(key)
			given[s] = given.get(s, []) + [key]
	_owed = []
	return _with({}, [{"type": "given", "given": given, "items": items.duplicate(true)}] if not given.is_empty() else [])


func shake() -> Dictionary:
	var done := super()
	if done.why == "":
		_used = false
		_saw = {}
	return done


## Why they can't use this now, or "" if they can. Everything may come straight from their machine.
func cant_use(socket: int, key, target = -1) -> String:
	if not is_on():
		return ROUND_OVER if is_over() else NO_HAND
	if socket != turn:
		return NOT_YOUR_TURN
	if not key in items[socket]:
		return NOT_YOURS
	if _used:
		return ONE_A_TURN
	if Items.needs_target(key) and not target in in_play():
		return Items.WHOSE
	return Items.refusal(key, socket, target, _hand.under(), _hand.standing())


## It's still their turn after this.
func use(socket: int, key, target = -1) -> Dictionary:
	var why := cant_use(socket, key, target)
	if why != "":
		return _refused(why)
	var secrets := {}
	match key:
		Items.PEEPHOLE:
			var saw := {"player": target, "value": _hand.peep(target, _rng)}
			_saw[socket] = _saw.get(socket, []) + [saw]
			secrets[socket] = {"saw": saw.duplicate()}
		Items.RABBITS_FOOT:
			target = socket
			_hand.shake_again(socket, _rng)
			for s in _saw: # what anyone saw there is gone
				_saw[s] = _saw[s].filter(func(it): return it.player != socket)
			secrets[socket] = {"mine": _hand.own(socket)}
		Items.PLIERS:
			_hand.pull(target, _rng)
			secrets[target] = {"mine": _hand.own(target)}
	items[socket].erase(key)
	_used = true
	return _with(secrets, [{
		"type": "item", "player": socket, "item": key, "target": target,
		"dice": _hand.under(), "items": items.duplicate(true),
	}])


func play(socket: int, move: Dictionary) -> Dictionary:
	if move.get("move") is String and move.move == ITEM:
		return use(socket, move.get("item"), move.get("target", -1))
	var done := super(socket, move)
	if done.why == "":
		_used = false
		for e in done.events:
			if e.type == "loss" and e.out:
				items[e.player] = []
			elif e.type == "loss" and e.charge:
				_owed.append(e.player)
	return done


func leave(socket: int) -> Dictionary:
	var done := super(socket)
	if done.why == "":
		items[socket] = []
		_owed.erase(socket)
		_saw = {}
		_used = false
	return done


## And what's in front of everyone, what this player has seen under other cups (it may have been pulled since), and how
## many dice are under each cup now.
func told(socket: int) -> Dictionary:
	var out := super(socket)
	out["items"] = items.duplicate(true)
	out["saw"] = _saw.get(socket, []).duplicate(true)
	out["used"] = _used
	if is_on():
		out.dice.merge(_hand.under(), true)
	return out


static func _with(secrets: Dictionary, events: Array) -> Dictionary:
	var out := _done(events)
	out["secrets"] = secrets
	return out


static func _refused(why: String) -> Dictionary:
	return {"why": why, "events": [], "secrets": {}}
