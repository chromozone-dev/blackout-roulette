## A round: hand after hand until one player has charges left, or nobody. Pure logic, and only the host has one: it holds
## the secrets (in hand.gd and guns.gd). Players get told(), and hear the events.
##
##   var round := Round.new([0, 1, 2, 3], 1, rng)
##   round.deal()                                                # a hand
##   round.play(2, {"move": "play", "cards": [0, 3]})            # those two, whatever they are
##   round.play(3, {"move": "liar"})
##   round.pull(2)                                               # when whoever was wrong has their gun to their head
##   round.play(2, {"move": "aim", "at": 1})                     # or, after Chaos or Master, for each who shoots
##
## Each of these gives {why, events}. If `why` isn't "", it was refused, that's what to tell whoever asked, and nothing
## has changed. Events are Dictionaries with a "type", safe to send to everyone:
##   hand       {number, starter, rank, cards: {socket: how many}, clicks: {socket: how many their gun has had}}
##   play       {player, count, which: the places in their hand they come from, left: how many they have now}
##   call       {caller, player: whose cards, count, rank, cards: what they were, verdict: hand.gd's TRUE, LIE, CHAOS or
##              MASTER, shooters: who pulls a trigger now, aiming: at someone else, or at themselves}
##   aimed      {player}: they've picked, and nobody hears who yet
##   shots      {shots: [{shooter, target, live, one_in: what the odds were}]}: all at once
##   left       {player, called_off: they left in the middle of a hand, which doesn't count}
##   round_won  {winner: -1 if nobody's left, health, max_health}
extends RefCounted

const Cards = preload("cards.gd")
const Hand = preload("hand.gd")
const Guns = preload("guns.gd")

const AIM := "aim"

const NO_HAND := "The cards aren't dealt yet."
const NOT_YOUR_TURN := "It isn't your turn."
const HAND_ON := "This hand isn't over yet."
const ROUND_OVER := "The round is over."
const NOT_PLAYING := "They aren't playing."
const NOT_SHOOTING := "You don't have a shot."
const NOT_THEM := "Pick someone else who's still in."

var seats: Array = []    # in the order of their turns, the ones who are out too
var health := {}         # socket -> charges
var max_health := 0
var number := 0          # which hand this is
var starter := -1        # who opens it, or the next one if there's none going on
var turn := -1
var aiming: Array = []   # who still has to pick someone
var guns: Guns
var _aims := {}          # socket -> who they picked. Nobody hears before they all have
var _pays := -1          # who's about to put it to their own head
var _hand: Hand          # SECRET, see hand.gd
var _rng: RandomNumberGenerator


## `starts`: who opens the first hand, by default the first seat.
func _init(sockets: Array, charges: int, rng: RandomNumberGenerator, starts := -1) -> void:
	seats = sockets.duplicate()
	max_health = charges
	_rng = rng
	for s in seats:
		health[s] = charges
	guns = Guns.new(seats, rng)
	starter = starts if starts in seats else seats[0]


## What everyone really has, as the game keeps it.
func put_right(charges: Dictionary) -> void:
	health.merge(charges, true)


func in_play() -> Array:
	return seats.filter(func(s): return health[s] > 0)


func is_over() -> bool:
	return in_play().size() < 2


## Is there a hand going on? It is until the last shot's been fired.
func is_on() -> bool:
	return _hand != null


## Everything this player may know, and all they may know: what's public, and their own cards ([] if they're out or just
## watching). It's put together from scratch, so nothing new gets in unless it's added here.
func told(socket: int) -> Dictionary:
	return {
		"you": socket,
		"mine": _hand.own(socket) if is_on() else [],
		"seats": seats.duplicate(),
		"health": health.duplicate(),
		"max_health": max_health,
		"number": number,
		"starter": starter,
		"turn": turn,
		"rank": _hand.rank if is_on() else Cards.ACE,
		"cards": _counts() if is_on() else {},
		"plays": _hand.plays.duplicate(true) if is_on() else [],
		"clicks": guns.clicks.duplicate(),
		"aiming": aiming.duplicate(),
	}


func _counts() -> Dictionary:
	var out := {}
	for s in in_play():
		out[s] = _hand.left(s)
	return out


## The next hand: everyone still in gets new cards.
func deal() -> Dictionary:
	if is_over():
		return _refused(ROUND_OVER)
	if is_on():
		return _refused(HAND_ON)
	if health[starter] <= 0:
		starter = _after(starter)
	_hand = Hand.new(in_play(), Cards.RANKS[_rng.randi_range(0, Cards.RANKS.size() - 1)], _rng)
	number += 1
	turn = starter
	return _done([{"type": "hand", "number": number, "starter": starter, "rank": _hand.rank, "cards": _counts(), "clicks": guns.clicks.duplicate()}])


## A player's move: {move: "play", cards: [places in their hand]}, {move: "liar"} or {move: "aim", at: socket}, straight
## from their machine.
func play(socket: int, move: Dictionary) -> Dictionary:
	if not is_on():
		return _refused(ROUND_OVER if is_over() else NO_HAND)
	if move.get("move") is String and move.move == AIM:
		return _aim(socket, move.get("at"))
	if socket != turn:
		return _refused(NOT_YOUR_TURN)
	var why := _hand.refusal(socket, move)
	if why != "":
		return _refused(why)
	return _done([_call(socket) if move.move == Hand.LIAR else _play(socket, move.cards)])


func _play(socket: int, which: Array) -> Dictionary:
	_hand.play(socket, which)
	turn = _hand.next_with_cards(socket, in_play())
	return {"type": "play", "player": socket, "count": which.size(), "which": which.duplicate(), "left": _hand.left(socket)}


func _call(socket: int) -> Dictionary:
	var last := _hand.standing()
	var shown := _hand.turn_over()
	turn = -1
	var shooters := [socket]
	match shown.verdict:
		Hand.LIE, Hand.MASTER: shooters = [last.player]
		Hand.CHAOS: shooters = _around(socket)
	var others: bool = shown.verdict in [Hand.CHAOS, Hand.MASTER]
	if others:
		aiming = shooters.duplicate()
		starter = socket # nobody was wrong, so it just goes on from there
	else:
		_pays = shooters[0]
		starter = _pays  # and nobody can catch them on the first cards
	return {
		"type": "call", "caller": socket, "player": last.player, "count": last.count, "rank": _hand.rank,
		"cards": shown.cards, "verdict": shown.verdict, "shooters": shooters, "aiming": others,
	}


## Testing (--blackout-rig=chaos): a move that gets this card played, with this many in all, and called.
func rigged(card: int, count := 1) -> Dictionary:
	if not _hand.standing().is_empty():
		return {"move": Hand.LIAR}
	for i in count:
		_hand.slip(turn, card, i)
	return {"move": Hand.PLAY, "cards": range(count)}


## Whoever was wrong pulls the trigger on themselves.
func pull(socket: int) -> Dictionary:
	if socket != _pays or not is_on():
		return _refused(NOT_SHOOTING)
	return _done(_fire([[socket, socket]]))


func _aim(socket: int, at) -> Dictionary:
	if not socket in aiming:
		return _refused(NOT_SHOOTING)
	if not at is int or at == socket or not at in in_play():
		return _refused(NOT_THEM)
	aiming.erase(socket)
	_aims[socket] = at
	var aimed := {"type": "aimed", "player": socket}
	if not aiming.is_empty():
		return _done([aimed])
	return _done([aimed] + _fire(_aims.keys().map(func(s): return [s, _aims[s]])))


## All at once: whoever's hit has fired as well. `who`: [[shooter, target]].
func _fire(who: Array) -> Array:
	var shots := []
	for pair in who:
		var odds := Guns.one_in(guns.clicks[pair[0]])
		shots.append({"shooter": pair[0], "target": pair[1], "live": guns.pull(pair[0]), "one_in": odds})
	for s in seats:
		if shots.any(func(shot): return shot.live and shot.target == s): # two at once are no worse than one
			health[s] = maxi(health[s] - 1, 0)
	_end_hand()
	return [{"type": "shots", "shots": shots}] + _winner()


func _end_hand() -> void:
	_hand = null
	turn = -1
	aiming = []
	_aims = {}
	_pays = -1


## Someone's gone. A hand they were in is called off, nobody's cards are shown and nobody shoots.
func leave(socket: int) -> Dictionary:
	if not socket in seats or health[socket] <= 0 or is_over():
		return _refused(NOT_PLAYING)
	var called_off := is_on()
	_end_hand()
	health[socket] = 0
	return _done([{"type": "left", "player": socket, "called_off": called_off}] + _winner())


func _winner() -> Array:
	var left := in_play()
	if left.size() > 1:
		return []
	return [{"type": "round_won", "winner": left[0] if left.size() == 1 else -1, "health": health[left[0]] if left.size() == 1 else 0, "max_health": max_health}]


## Everyone who's in, this one first.
func _around(socket: int) -> Array:
	var all := in_play()
	var at := all.find(socket)
	return all.slice(at) + all.slice(0, at)


## The next one still in, going around.
func _after(socket: int) -> int:
	var at := seats.find(socket)
	for i in range(1, seats.size()):
		var s: int = seats[(at + i) % seats.size()]
		if health[s] > 0:
			return s
	return socket


static func _done(events: Array) -> Dictionary:
	return {"why": "", "events": events}


static func _refused(why: String) -> Dictionary:
	return {"why": why, "events": []}
