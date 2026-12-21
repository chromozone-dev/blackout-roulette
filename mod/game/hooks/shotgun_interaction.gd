## Hook: reports every shot once it lands. ShootingOutcome runs on the shooter's instance, once
## per shot on every client, at the moment of the bang (an animation track calls it).
extends "res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd"


func ShootingOutcome():
	var shooter := active_shooter_socket_self
	var target := active_shooter_socket_target
	var shell := String(active_shooter_shell)
	var sawed := active_shooter_shotgun_damage >= 2
	await super()
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.report_shot(shooter, target, shell, sawed)
