## Hook: reports every shot as it goes off and once it has landed, and every shell that leaves the
## gun. ShootingOutcome runs on the shooter's instance, once per shot on every client, at the moment
## of the bang (an animation track calls it).
extends "res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd"

const Bridge = preload("bridge.gd")

## The packet of the shot or the item that takes the next shell out.
var shell_cause := {}
var _shot_packet := {}


func ReceivePacket_PickUpShotgun(packet : Dictionary = {}):
	var gun = Bridge.gun(self)
	if gun != null and packet.sent_from_socket == properties.socket_number:
		gun.gun_moved(properties, "pick up")
	super(packet)


## You're holding it, and can pick who to shoot: not the ones the gamemode rules out.
func PickupShotgun_FirstPerson():
	var gun = Bridge.gun(self)
	if gun != null and not gun.aims(): # the same, without the picking
		SetShotgunVisible_Local(true)
		SetShotgunVisible_Global(false)
		PlaySound_ShotgunFoley(true, "pickup")
		animator_shotgun.play("pick up shotgun")
		await get_tree().create_timer(1.15, false).timeout
		cam.BeginLerp("select opponent")
		return
	await super()
	gun = Bridge.gun(self)
	if gun == null:
		return
	var all: Array = intermediary.instance_handler.instance_property_array
	var allowed: Array = gun.targets(int(properties.socket_number), all.map(func(p): return int(p.socket_number)))
	for p in all:
		if not int(p.socket_number) in allowed:
			p.hover_pan.Disable()


func DropShotgun():
	var gun = Bridge.gun(self)
	if gun != null:
		gun.gun_moved(properties, "drop")
	await super()


## A click on another player. If you're picking one for an item, that's all it is.
func Shoot(hoverpan_intbranch : MP_InteractionBranch, overriding_intbranch_with_socket : int = 5):
	var gun = Bridge.gun(self)
	if gun != null and is_instance_valid(gun.picker) and gun.picker.props == properties:
		gun.picker.choose(int(hoverpan_intbranch.properties.socket_number) if hoverpan_intbranch != null else overriding_intbranch_with_socket)
		return
	super(hoverpan_intbranch, overriding_intbranch_with_socket)


## Every player instance gets every "shoot user" packet; remember what the host put on it.
func ReceivePacket_Shoot(packet_dictionary : Dictionary = {}):
	_shot_packet = packet_dictionary
	var gun = Bridge.gun(self)
	if gun != null and packet_dictionary.sent_from_socket == properties.socket_number:
		gun.gun_moved(properties, "shoot")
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
