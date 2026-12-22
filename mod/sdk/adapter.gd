## What a mutation does in one gamemode. A mutation has one adapter per gamemode it supports, in
## mutations/<mutation>/<gamemode>/adapter.gd, so what it does in one mode never leaks into another.
##
## This is only what every gamemode has in common. Each kind of gamemode adds its own events:
## adapters for the games played with the gun extend gun/gun_adapter.gd.
extends RefCounted

var session  # sdk/session.gd
var mutation # the sdk/mutation.gd this belongs to
var mode     # the sdk/gamemode.gd being played


## The mutation is in play from now on.
func enter() -> void:
	pass


## It isn't after all: put everything back. (Not called when the match ends: its scene goes anyway.)
func leave() -> void:
	pass


## Every frame of a match, while in play.
func tick(_delta: float) -> void:
	pass


## Keys and clicks during a match, before the game sees them. True: handled, keep it from the game.
func input(_event: InputEvent) -> bool:
	return false


# --- Packets ------------------------------------------------------------------------------------
# A player asks the host ("... request"); the host answers everyone. The game can carry extra keys
# on both, so a choice rides on the request and the host's decision on the answer.

## The player asking, on its way to the host.
func mark_request(_packet: Dictionary) -> void:
	pass


## Host: the game is about to answer this request, and has answered it.
func begin_request(_packet: Dictionary) -> void:
	pass


func end_request(_packet: Dictionary) -> void:
	pass


## Host: a packet on its way to everyone. It comes past more than once: stamp it only the first time.
func stamp(_packet: Dictionary) -> void:
	pass
