## Hook: reports every shot once it lands. ShootingOutcome runs on the shooter's instance, once
## per shot on every client, at the moment of the bang (an animation track calls it).
## Also plays Liquid Courage (core/courage.gd): a shot the host stamped as saved does no damage.
extends "res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd"

const Courage = preload("../../core/courage.gd")
const Barrels = preload("../../core/barrels.gd")

var _courage_saved := false
## Double Barrel: the barrel the shell(s) now leaving the gun came from (-1: ordinary shotgun).
var barrel_out := -1
var _barrel := -1
var _lives := 0


## Every player instance gets every "shoot user" packet; remember the host's verdict here.
func ReceivePacket_Shoot(packet_dictionary : Dictionary = {}):
	_courage_saved = Courage.saved(packet_dictionary)
	_barrel = Barrels.of(packet_dictionary)
	_lives = Barrels.lives_of(packet_dictionary)
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null and packet_dictionary.sent_from_socket == properties.socket_number:
		mod.gun_snapshots("shoot_%s_%s" % ["fp" if properties.is_active else "tp", packet_dictionary.shooter_socket_target_direction], [0.7, 1.12, 1.2, 1.4, 2.2, 2.45, 2.55, 2.65, 2.75, 2.85, 2.95, 3.1])
	super(packet_dictionary)


func ShootingOutcome():
	var shooter := active_shooter_socket_self
	var target := active_shooter_socket_target
	var shell := String(active_shooter_shell)
	var sawed := active_shooter_shotgun_damage >= 2
	barrel_out = _barrel
	if _barrel == Barrels.BOTH and _lives >= 2:
		active_shooter_shotgun_damage *= 2 # someone inverted the blank: both hit
	var mod = get_node_or_null("/root/BlackoutRoulette")
	var saved := _courage_saved and shell == "live" and shooter == target
	_courage_saved = false
	if saved:
		# The live still goes off and they still black out; it just costs no charge.
		active_shooter_shotgun_damage = 0
		if mod != null:
			mod.courage.spend(shooter)
	if mod != null:
		mod.on_fire(shooter, _barrel, _lives)
	await super()
	if mod != null:
		mod.report_shot(shooter, target, shell, sawed, saved, _barrel)


## Runs on every machine when a shell leaves the gun: fired, or racked by a beer.
func RemoveFirstShellFromSequence():
	super()
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.on_shell_out(barrel_out, int(properties.socket_number))
	barrel_out = -1
