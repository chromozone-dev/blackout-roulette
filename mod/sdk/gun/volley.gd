## Guns that go off in the same moment, everyone's own (revolver/own.gd). The game's shot can't do that: whose it is, and
## what was in it, is one for the whole table. This does what that does (MP_ShotgunInteraction's ShootingOutcome), for
## as many as there are, and mutations hear about each of them as usual. Every machine runs it.
extends RefCounted

const Own = preload("revolver/own.gd")

const LIVE := "live"
const BLANK := "blank"
const BANG := 0.1       # seconds from the finger to the bang
const NOBODY := -2      # to the game: the round's been won, by someone who isn't there

const FLASH := Color(1.0, 0.61, 0.29)
const FLASH_ENERGY := 60.0
const FLASH_SIZE := 2.2


## `shots`: [{shooter, target, live}]. The guns are up and cocked. Returns once it's done what it does.
static func fire(session, looks, shots: Array) -> void:
	var table = session.table
	for shot in shots:
		var gun: Own = looks.own(shot.shooter)
		if gun != null:
			gun.fire(shot.live, shot.shooter == shot.target)
	await session.get_tree().create_timer(BANG, false).timeout
	if not table.in_match():
		return
	var im = table.intermediary()
	var events := []
	var hurt := {} # socket -> [how much, by whom]: two at once are no worse than the worst of them
	for shot in shots:
		if table.props(shot.shooter) == null or table.props(shot.target) == null: # they've left
			continue
		var event: Dictionary = session.mode.shot_fired(shot.shooter, shot.target, LIVE if shot.live else BLANK, 1, {})
		events.append(event)
		if shot.live:
			_seen(session, looks, shot, event)
			if not hurt.has(shot.target) or hurt[shot.target][0] < event.damage:
				hurt[shot.target] = [event.damage, shot.shooter]
	if not hurt.is_empty():
		im.anim_pp_muzzle_flash.play("pp muzzle flash")
	for s in hurt:
		_hit(session, looks, s, hurt[s][0], hurt[s][1])
	_music(table)
	for event in events:
		session.mode.shot_landed(event)


## The flash, the smoke, the blood.
static func _seen(session, looks, shot: Dictionary, event: Dictionary) -> void:
	var by = session.table.props(shot.shooter)
	var at = session.table.props(shot.target)
	by.stat_damage_dealt += event.damage
	if shot.shooter == shot.target:
		by.stat_number_of_times_shot_self_with_live += 1
	if by.is_active:
		by.cam_shaker.Shake()
	at.cam_shaker.Shake()
	var gun: Own = looks.own(shot.shooter)
	if gun != null:
		flash(gun, by.shotgun.muzzle_flash_plane)
		var smoke = by.shotgun.smoke
		smoke.SpawnSmoke(smoke.smoke_parent.global_transform.affine_inverse() * (gun.global_transform * Own.MUZZLE))
	var from: String = by.shotgun.GetDirection(shot.target, shot.shooter)
	at.particles_shooting.SpawnBlood({"left": Vector3(0, 47, 0), "right": Vector3(0, -55, 0)}.get(from, Vector3.ZERO))


## At this gun's muzzle: a light, and the game's own flash in small.
static func flash(gun: Own, plane: Node3D) -> void:
	var light := OmniLight3D.new()
	light.light_color = FLASH
	light.light_energy = FLASH_ENERGY
	light.omni_range = 32.0
	light.position = Own.MUZZLE + Vector3(0, 0, -0.4)
	gun.add_child(light)
	var fading := light.create_tween()
	fading.tween_property(light, "light_energy", 0.0, 0.08)
	fading.tween_callback(light.queue_free)
	if plane is MeshInstance3D:
		var plume := MeshInstance3D.new()
		plume.mesh = plane.mesh
		for i in plane.get_surface_override_material_count():
			plume.set_surface_override_material(i, plane.get_surface_override_material(i))
		plume.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3.ONE * FLASH_SIZE), Own.MUZZLE) # it points along -Y
		gun.add_child(plume)
		var gone := plume.create_tween()
		gone.tween_interval(0.05)
		gone.tween_callback(plume.queue_free)


static func _hit(session, looks, socket: int, damage: int, by: int) -> void:
	var p = session.table.props(socket)
	for each in session.table.all_props():
		each.running_fast_revival = true # there's always something else coming
	if damage <= 0:
		return
	p.health_current = maxi(int(p.health_current) - damage, 0)
	p.death.DeathRequest(p.shotgun.GetDirection(socket, by))
	var gun: Own = looks.own(socket)
	if gun != null:
		gun.fall()


static func _music(table) -> void:
	var alive: Array = table.all_props().filter(func(p): return p.health_current > 0)
	if alive.size() == 1:
		alive[0].shotgun.CheckIfFinalShot()
	elif alive.is_empty(): # the same, without counting them
		table.all_props()[0].shotgun.CheckIfFinalShot_OnLastDisconnect()
