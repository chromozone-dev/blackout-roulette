## Hook: reports every shot as it goes off and once it has landed, and every shell that leaves the
## gun. ShootingOutcome runs on the shooter's instance, once per shot on every client, at the moment
## of the bang (an animation track calls it).
extends "res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd"

const Bridge = preload("bridge.gd")

## The packet of the shot or the item that takes the next shell out.
var shell_cause := {}
var _shot_packet := {}


## Every player instance gets every "shoot user" packet; remember what the host put on it.
func ReceivePacket_Shoot(packet_dictionary : Dictionary = {}):
	_shot_packet = packet_dictionary
	var gun = Bridge.gun(self)
	if gun != null and packet_dictionary.sent_from_socket == properties.socket_number:
		gun.session.dev.gun_shot_snapshots(properties, packet_dictionary)
	super(packet_dictionary)


func ShootingOutcome():
	var gun = Bridge.gun(self)
	if gun == null:
		await super()
		return
	var shot: Dictionary = gun.shot_fired(active_shooter_socket_self, active_shooter_socket_target,
		String(active_shooter_shell), active_shooter_shotgun_damage, _shot_packet)
	active_shooter_shotgun_damage = shot.damage
	shell_cause = _shot_packet
	_shot_packet = {}
	await super()
	gun.shot_landed(shot)


## Runs on every machine when a shell leaves the gun: fired, or racked by a beer.
func RemoveFirstShellFromSequence():
	super()
	var gun = Bridge.gun(self)
	if gun != null:
		gun.shell_out(int(properties.socket_number), shell_cause)
	shell_cause = {}
