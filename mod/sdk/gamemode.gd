## A gamemode: the game being played at the table. One is played per match, with any mutations that
## have an adapter for it. To make one: extend this (or gun/gun_mode.gd for a game with the gun), add
## INFO {id, title, about, everyone (it can't be played unless every player has the mod)}, and list it
## in catalog.gd.
extends RefCounted

const Adapter = preload("adapter.gd")

var session                 # sdk/session.gd
var adapters: Array = []    # one per mutation that supports this mode, in play or not


## The adapters of the mutations in play: the only ones that hear anything.
func playing() -> Array:
	return adapters.filter(func(a): return a.mutation.on)


## It's the one being played: change what it changes.
func enter() -> void:
	pass


## It isn't after all: put everything back. (Not called when the match ends: its scene goes anyway.)
func leave() -> void:
	pass


## Match settings that suit it (see gun/gun_adapter.gd), like a mutation's.
func needs() -> Dictionary:
	return {}


## Lines for the card at the start of the match.
func banner() -> Array:
	return []


## Host, before the first round: the game's own match customization, with what this mode and its
## mutations need filled in. Returns a copy.
func tune(customization: Dictionary, _recommended: bool) -> Dictionary:
	return customization.duplicate(true)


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
