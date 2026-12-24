## A round: hand after hand until one player has charges left. Pure logic, and only the host has one: it holds the
## secrets (in hand.gd). Players get told(), and hear the events.
##
##   var round := Round.new([0, 1, 2, 3], 3, {"cost": "charge"}, rng)
##   round.shake()                                               # a hand
##   round.play(2, {"move": "bid", "count": 4, "face": 5})       # four fives
##   round.play(3, {"move": "liar"})                             # or "spot_on"; then shake() again
##
## Each of these gives {why, events}. If `why` isn't "", it was refused, that's what to tell whoever asked, and nothing
## has changed. Events are Dictionaries with a "type", safe to send to everyone:
##   hand       {number, starter, dice: {socket: how many}}: everyone's shaken
##   bid        {player, count, face, over: the {count, face} it beat, or {}}
##   call       {caller, call: "liar" or "spot_on", bidder, count, face, cups: {socket: dice}, found: how many
##              there were, right: was the caller, losers: [sockets, in the order they pay]}: all dice are shown
##   loss       {player, charge, die: what it cost them, true or false; health, max_health, dice: what they have
##              now; out}
##   regain     {player, charge, die, health, max_health, dice}
##   left       {player, called_off: they left in the middle of a hand, which doesn't count}
##   round_won  {winner, health, max_health}
extends RefCounted

const Bids = preload("bids.gd")
const Hand = preload("hand.gd")
const Stakes = preload("stakes.gd")

const NO_HAND := "The dice aren't shaken yet."
const NOT_YOUR_TURN := "It isn't your turn."
const NO_SPOT_ON := "Spot on isn't played here."
const HAND_ON := "This hand isn't over yet."
const ROUND_OVER := "The round is over."
const NOT_PLAYING := "They aren't playing."

var rules: Dictionary
var seats: Array = []    # in the order of their turns, the ones who are out too
var health := {}         # socket -> charges. What they really have is the game's business: put_right()
var max_health := 0
var dice := {}           # socket -> how many
var number := 0          # which hand this is
var starter := -1        # who opens it, or the next one if there's none going on
var turn := -1
var _way := 1            # which way around the turns go
var _hand: Hand          # SECRET, see hand.gd
var _rng: RandomNumberGenerator


## `starts`: who opens the first hand, by default the first seat.
func _init(sockets: Array, charges: int, settings: Dictionary, rng: RandomNumberGenerator, starts := -1) -> void:
	seats = sockets.duplicate()
	max_health = charges
	rules = Stakes.read(settings)
	_rng = rng
	for s in seats:
		health[s] = charges
		dice[s] = Stakes.DICE
	starter = starts if starts in seats else seats[0]


func in_play() -> Array:
	return seats.filter(func(s): return health[s] > 0)


func is_over() -> bool:
	return in_play().size() < 2


## Is there a hand going on?
func is_on() -> bool:
	return _hand != null and not _hand.over


## Everything this player may know, and all they may know: what's public, and their own dice ([] if they're out or just
## watching). It's put together from scratch, so nothing new gets in unless it's added here.
func told(socket: int) -> Dictionary:
	return {
		"you": socket,
		"mine": _hand.own(socket) if _hand != null else [],
		"seats": seats.duplicate(),
		"health": health.duplicate(),
		"max_health": max_health,
		"dice": dice.duplicate(),
		"number": number,
		"starter": starter,
		"turn": turn,
		"bids": _hand.bids.duplicate(true) if is_on() else [],
		"rules": rules.duplicate(),
	}


## The next hand: everyone still in shakes their dice.
func shake() -> Dictionary:
	if is_over():
		return _refused(ROUND_OVER)
	if is_on():
		return _refused(HAND_ON)
	if health[starter] <= 0: # something else got them
		starter = _after(starter)
	var shaken := {}
	for s in in_play():
		shaken[s] = dice[s]
	_hand = Hand.new(shaken, _rng)
	number += 1
	turn = starter
	return _done([{"type": "hand", "number": number, "starter": starter, "dice": shaken}])


## A player's move: {move: "bid", count, face}, {move: "liar"} or {move: "spot_on"}, straight from their machine.
func play(socket: int, move: Dictionary) -> Dictionary:
	if not is_on():
		return _refused(ROUND_OVER if is_over() else NO_HAND)
	if socket != turn:
		return _refused(NOT_YOUR_TURN)
	var why := _hand.refusal(move)
	if why == "" and move.move == Hand.SPOT_ON and rules.spot_on == Stakes.OFF:
		why = NO_SPOT_ON
	if why != "":
		return _refused(why)
	return _done(_bid(socket, move) if move.move == Hand.BID else _call(socket, move.move))


## What everyone really has: an item gives a charge back, or keeps someone in who'd have lost their last one.
func put_right(charges: Dictionary) -> void:
	for s in charges:
		health[s] = charges[s]
		if charges[s] <= 0:
			dice[s] = 0
		elif dice[s] <= 0:
			dice[s] = Stakes.DICE


## The turns go the other way around from here, until the round's over.
func turn_back() -> void:
	_way = -_way


## Someone's gone: they left the match, or something other than the dice took their last charge. A hand they were in
## is called off, nobody's dice are shown and nobody pays: with their dice gone the bids mean something else.
func leave(socket: int) -> Dictionary:
	if not socket in seats or dice[socket] <= 0 or is_over():
		return _refused(NOT_PLAYING)
	var called_off := is_on()
	_hand = null
	turn = -1
	health[socket] = 0
	dice[socket] = 0
	if starter == socket:
		starter = _after(socket)
	return _done([{"type": "left", "player": socket, "called_off": called_off}] + _winner())


## Testing (--blackout-spot-on): a move that gets someone to call spot on and be right, {} if it's too late for that.
func spot_on_soon() -> Dictionary:
	var bid := _hand.standing()
	if not bid.is_empty() and _hand.count(bid.face) == bid.count:
		return {"move": Hand.SPOT_ON}
	for face in Bids.FACES:
		var move := {"move": Hand.BID, "count": _hand.count(face), "face": face}
		if _hand.refusal(move) == "":
			return move
	return {}


func _bid(socket: int, move: Dictionary) -> Array:
	var over := _hand.standing()
	_hand.bid(socket, move.count, move.face)
	turn = _after(socket)
	return [{
		"type": "bid", "player": socket, "count": move.count, "face": move.face,
		"over": {} if over.is_empty() else {"count": over.count, "face": over.face},
	}]


func _call(socket: int, call: String) -> Array:
	var bid := _hand.standing()
	var shown := _hand.lift()
	var right: bool = shown.found < bid.count if call == Hand.LIAR else shown.found == bid.count
	var losers := [socket]
	if right and call == Hand.LIAR:
		losers = [bid.player]
	elif right:
		losers = _around(socket) if rules.spot_on == Stakes.OTHERS else []
	var events := [{
		"type": "call", "caller": socket, "call": call, "bidder": bid.player, "count": bid.count, "face": bid.face,
		"cups": shown.cups, "found": shown.found, "right": right, "losers": losers.duplicate(),
	}]
	for s in losers:
		events.append(_change("loss", s, Stakes.after_losing(rules.cost, health[s], dice[s])))
	if losers.is_empty():
		var now := Stakes.after_regaining(rules.cost, health[socket], dice[socket], max_health)
		if now.health > health[socket] or now.dice > dice[socket]: # nothing to get back: just the glory
			events.append(_change("regain", socket, now))
	# The loser opens the next one, where nobody can catch them. If they're out, whoever's after them. If everyone else
	# lost it's the one whose bid it was, and if nobody did the one who called.
	starter = socket if losers.is_empty() else losers[-1]
	turn = -1
	return events + _winner()


func _change(type: String, socket: int, now: Dictionary) -> Dictionary:
	var event := {
		"type": type, "player": socket, "charge": now.health != health[socket],
		# With new dice for a lost charge they have more than before, but they did lose their last one.
		"die": now.dice != dice[socket] and rules.cost != Stakes.CHARGE,
		"health": now.health, "max_health": max_health, "dice": now.dice,
	}
	if type == "loss":
		event["out"] = now.health <= 0
	health[socket] = now.health
	dice[socket] = now.dice
	return event


func _winner() -> Array:
	var left := in_play()
	if left.size() != 1:
		return []
	return [{"type": "round_won", "winner": left[0], "health": health[left[0]], "max_health": max_health}]


## Everyone else who's in, starting after this one. So whoever bid last comes last.
func _around(socket: int) -> Array:
	var out := []
	var s := _after(socket)
	while s != socket:
		out.append(s)
		s = _after(s)
	return out


## The next one still in, going around.
func _after(socket: int) -> int:
	var at := seats.find(socket)
	for i in range(1, seats.size()):
		var s: int = seats[posmod(at + i * _way, seats.size())]
		if health[s] > 0:
			return s
	return socket


static func _done(events: Array) -> Dictionary:
	return {"why": "", "events": events}


static func _refused(why: String) -> Dictionary:
	return {"why": why, "events": []}
