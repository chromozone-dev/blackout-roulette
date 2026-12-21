## Hook: reports every shot once it lands. ShootingOutcome runs on the shooter's instance, once
## per shot on every client, at the moment of the bang (an animation track calls it).
## Also plays Liquid Courage (core/courage.gd): a shot the host stamped as saved does no damage.
extends "res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd"

const Courage = preload("../../core/courage.gd")

var _courage_saved := false


## Every player instance gets every "shoot user" packet; remember the host's verdict here.
func ReceivePacket_Shoot(packet_dictionary : Dictionary = {}):
	_courage_saved = Courage.saved(packet_dictionary)
	super(packet_dictionary)


func ShootingOutcome():
	var shooter := active_shooter_socket_self
	var target := active_shooter_socket_target
	var shell := String(active_shooter_shell)
	var sawed := active_shooter_shotgun_damage >= 2
	var mod = get_node_or_null("/root/BlackoutRoulette")
	var saved := _courage_saved and shell == "live" and shooter == target
	_courage_saved = false
	if saved:
		# The live still goes off and they still black out; it just costs no charge.
		active_shooter_shotgun_damage = 0
		if mod != null:
			mod.courage.spend(shooter)
	await super()
	if mod != null:
		mod.report_shot(shooter, target, shell, sawed, saved)
