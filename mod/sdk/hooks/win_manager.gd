## Hook: someone won a round. Reported before the game clears the health displays.
extends "res://multiplayer/scripts/global scripts/MP_WinManager.gd"

const Bridge = preload("bridge.gd")


func WinRoutine(winning_socket_number : int = -1):
	var gun = Bridge.gun(self)
	if gun != null:
		gun.round_won(winning_socket_number)
	await super(winning_socket_number)
