## A round with items (../items/catalog.gd): the one the gamemode plays. round.gd is the same without them. Pure logic, and
## only the host has one. Who has which is the game's business, like any item's: this is what they do to the dice.
##
##   round.use(0, Items.PEEPHOLE, 2) # before their move, as many as they like
##   round.play(0, {"move": "liar"})
##
## Using one gives {why, events, secrets} like round.gd's {why, events}. `secrets` is {socket: what only they may hear}:
## {"saw": {player, value}} or {"mine": their dice now}. Send each to that player alone; events go to everyone:
##   dice_item  {player, item, target: whose cup (their own for the foot), dice: {socket: how many are under it now}}.
##              Never which die it was: a cup is sorted, so that alone would say something.
extends "round.gd"

const Items = preload("../items/catalog.gd")

var _saw := {} # SECRET: socket -> [{player, value}], in this hand


func shake() -> Dictionary:
	var done := super()
	if done.why == "":
		_saw = {}
	return done


## Why they can't use this now, or "" if they can. The target may come straight from their machine.
func cant_use(socket: int, id: int, target = -1) -> String:
	if not is_on():
		return ROUND_OVER if is_over() else NO_HAND
	if socket != turn:
		return NOT_YOUR_TURN
	return Items.refusal(id, socket, target, _hand.under(), _hand.standing())


## It's still their turn after this.
func use(socket: int, id: int, target = -1) -> Dictionary:
	var why := cant_use(socket, id, target)
	if why != "":
		return {"why": why, "events": [], "secrets": {}}
	var secrets := {}
	match id:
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
	return {"why": "", "secrets": secrets, "events": [{"type": "dice_item", "player": socket, "item": id, "target": target, "dice": _hand.under()}]}


func leave(socket: int) -> Dictionary:
	var done := super(socket)
	if done.why == "":
		_saw = {}
	return done


## And what this player has seen under other cups (it may have been pulled since), and how many dice are under each cup now.
func told(socket: int) -> Dictionary:
	var out := super(socket)
	out["saw"] = _saw.get(socket, []).duplicate(true)
	if is_on():
		out.dice.merge(_hand.under(), true)
	return out
