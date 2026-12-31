## A gamemode: the game being played at the table. One is played per match, with any mutations that
## have an adapter for it. To make one: extend this (or gun/gun_mode.gd for a game with the gun), add
## INFO {id, title, about, everyone (it can't be played unless every player has the mod)}, and list it
## in catalog.gd.
extends RefCounted

const Adapter = preload("adapter.gd")

var session                 # sdk/session.gd
var adapters: Array = []    # one per mutation that supports this mode, in play or not


## The items it brings, if any: specs for sdk/gun/items/installer.gd.
static func new_items() -> Array:
	return []


## The adapters of the mutations in play: the only ones that hear anything.
func playing() -> Array:
	return adapters.filter(func(a): return a.mutation.on)


## It's the one being played: change what it changes.
func enter() -> void:
	pass


## It isn't after all: put everything back. (Not called when the match ends: its scene goes anyway.)
func leave() -> void:
	pass


## Right after enter(): get ready what takes time. Can await.
func prepare() -> void:
	pass


## Client: what the host should know about this machine. Host: session.reports(session.GAMEMODE).
func report() -> Dictionary:
	return {}


## Host: who's here, or what they reported, changed.
func on_roster() -> void:
	pass


## Match settings that suit it, with this many players (see gun/gun_adapter.gd), like a mutation's.
func needs(_players := 4) -> Dictionary:
	return {}


## Lines for the card at the start of the match.
func banner() -> Array:
	return []


## Host, before the first round: the game's own match customization, less what makes no sense here. `fill`: also fill in what
## suits this mode and its mutations (if the lobby hasn't, ui/lobby_settings.gd). Returns a copy.
func tune(customization: Dictionary, _fill: bool) -> Dictionary:
	return customization.duplicate(true)


# --- Turns of its own, if it has any ----------------------------------------------------------------

## Every machine: what the host said (session.tell()).
func receive(_about: String, _payload: Dictionary) -> void:
	pass


## Host: what the player at `socket` wants (session.ask()). Anything can be in it: it comes from their machine.
func asked(_socket: int, _about: String, _payload: Dictionary) -> void:
	pass


## Testing: whose turn it is if that's not the game's own business (-1), or NOBODY's right now; and playing it for a bot.
const NOBODYS_TURN := -2


func bot_turn() -> int:
	return -1


func play_bot(_socket: int, _rng: RandomNumberGenerator) -> void:
	pass


## One of your own items the bot wants to use first: {item: its id, target: who it's for}, or {}.
func bot_item(_socket: int, _rng: RandomNumberGenerator) -> Dictionary:
	return {}


func tick(delta: float) -> void:
	for a in playing():
		a.tick(delta)


func input(event: InputEvent) -> bool:
	return playing().any(func(a): return a.input(event))


# --- Packets (see adapter.gd) ---------------------------------------------------------------------

func mark_request(packet: Dictionary) -> void:
	for a in playing():
		a.mark_request(packet)


## False: refuse it, the game never sees it.
func begin_request(packet: Dictionary) -> bool:
	for a in playing():
		a.begin_request(packet)
	return true


func end_request(packet: Dictionary) -> void:
	for a in playing():
		a.end_request(packet)


func stamp(packet: Dictionary) -> void:
	for a in playing():
		a.stamp(packet)
