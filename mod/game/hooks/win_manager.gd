## Hook: someone won a round. Reported before the game clears the health displays.
extends "res://multiplayer/scripts/global scripts/MP_WinManager.gd"


func WinRoutine(winning_socket_number : int = -1):
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.report_round_won(winning_socket_number)
	await super(winning_socket_number)
