extends "res://tests/test_case.gd"
## Several guns at once (sdk/gun/volley.gd), and where someone's own revolver points (sdk/gun/revolver/own.gd).

const Volley = preload("res://mod/sdk/gun/volley.gd")
const Own = preload("res://mod/sdk/gun/revolver/own.gd")
const Heads = preload("res://mod/sdk/heads.gd")
const SeatTable = preload("res://mod/sdk/table.gd")


## Whatever's called on it, it only keeps count.
class Thing:
	extends RefCounted
	var log := []
	var smoke_parent := Node3D.new()
	func play(what: String) -> void: log.append(what)
	func Shake() -> void: log.append("shake")
	func SpawnSmoke(_at: Vector3) -> void: log.append("smoke")
	func SpawnBlood(turned: Vector3) -> void: log.append(turned)
	func DeathRequest(from: String) -> void: log.append(from)


class Shotgun:
	extends Thing
	var smoke := Thing.new()
	var muzzle_flash_plane = null
	func GetDirection(me: int, them: int) -> String: return ["self", "left", "forward", "right"][posmod(them - me, 4)]
	func CheckIfFinalShot() -> void: log.append("last one")
	func CheckIfFinalShot_OnLastDisconnect() -> void: log.append("nobody")


class Player:
	extends RefCounted
	var health_current := 1
	var is_active := false
	var running_fast_revival := false
	var stat_damage_dealt := 0
	var stat_number_of_times_shot_self_with_live := 0
	var cam_shaker := Thing.new()
	var particles_shooting := Thing.new()
	var death := Thing.new()
	var shotgun := Shotgun.new()


class Intermediary:
	extends RefCounted
	var anim_pp_muzzle_flash := Thing.new()


class Table:
	extends RefCounted
	var players := {}
	var im := Intermediary.new()
	func in_match() -> bool: return true
	func props(socket: int): return players.get(socket)
	func all_props() -> Array: return players.values()
	func intermediary(): return im


class Mode:
	extends RefCounted
	var fired := []
	var landed := []
	func shot_fired(shooter: int, target: int, shell: String, damage: int, _packet: Dictionary) -> Dictionary:
		var e := {"shooter": shooter, "target": target, "shell": shell, "damage": damage if shell == "live" else 0}
		fired.append(e)
		return e
	func shot_landed(event: Dictionary) -> void: landed.append(event)


class Session:
	extends RefCounted
	var table := Table.new()
	var mode := Mode.new()
	var loop: SceneTree
	func get_tree() -> SceneTree: return loop


class Looks:
	extends RefCounted
	func own(_socket: int): return null # nothing to draw


func _match(charges := 1) -> Session:
	var s := Session.new()
	s.loop = tree()
	for i in 4:
		s.table.players[i] = Player.new()
		s.table.players[i].health_current = charges
	return s


func _shot(shooter: int, target: int, live: bool) -> Dictionary:
	return {"shooter": shooter, "target": target, "live": live}


func _health(s: Session) -> Array:
	return s.table.players.values().map(func(p): return p.health_current)


func _done(s: Session) -> void:
	for p in s.table.players.values():
		for t in [p.cam_shaker, p.particles_shooting, p.death, p.shotgun, p.shotgun.smoke]:
			t.smoke_parent.free()
	s.table.im.anim_pp_muzzle_flash.smoke_parent.free()


func test_two_at_one_target_are_no_worse_than_one() -> void:
	var s := _match(3)
	await Volley.fire(s, Looks.new(), [_shot(0, 2, true), _shot(1, 2, true), _shot(2, 1, false), _shot(3, 0, true)])
	eq(_health(s), [2, 3, 2, 3])
	eq(s.table.players[2].death.log, ["forward"], "they die, or not, once")
	eq(s.table.players[2].particles_shooting.log.size(), 2, "bleeding from both")
	eq(s.table.players[1].death.log, [])
	eq([s.table.players[0].stat_damage_dealt, s.table.players[2].stat_damage_dealt], [1, 0])
	eq(s.mode.fired.map(func(e): return e.shell), ["live", "live", "blank", "live"], "mutations hear about each")
	eq(s.mode.landed, s.mode.fired, "and again when it's done")
	eq(s.table.im.anim_pp_muzzle_flash.log.size(), 1, "one flash")
	_done(s)


func test_the_last_one_and_nobody() -> void:
	var s := _match()
	await Volley.fire(s, Looks.new(), [_shot(0, 1, true), _shot(1, 2, true), _shot(2, 3, true), _shot(3, 1, true)])
	eq(_health(s), [1, 0, 0, 0], "whoever's hit has fired as well")
	eq(s.table.players[0].shotgun.log, ["last one"])
	_done(s)
	s = _match()
	await Volley.fire(s, Looks.new(), [_shot(0, 1, true), _shot(1, 2, true), _shot(2, 3, true), _shot(3, 0, true)])
	eq(_health(s), [0, 0, 0, 0])
	eq(s.table.players[0].shotgun.log, ["nobody"], "the music stops all the same")
	_done(s)


func test_all_clicks_and_yourself() -> void:
	var s := _match()
	await Volley.fire(s, Looks.new(), [_shot(1, 1, false)])
	eq([_health(s), s.table.im.anim_pp_muzzle_flash.log], [[1, 1, 1, 1], []])
	ok(not s.table.players[1].running_fast_revival)
	await Volley.fire(s, Looks.new(), [_shot(1, 1, true)])
	eq(s.table.players[1].death.log, ["self"])
	eq(s.table.players[1].stat_number_of_times_shot_self_with_live, 1)
	_done(s)


func test_whoever_has_left_neither_shoots_nor_dies() -> void:
	var s := _match()
	var gone: Player = s.table.players[2]
	s.table.players.erase(2)
	await Volley.fire(s, Looks.new(), [_shot(0, 2, true), _shot(2, 1, true), _shot(3, 0, true)])
	eq(_health(s), [0, 1, 1])
	eq(s.mode.fired.size(), 1)
	s.table.players[2] = gone
	_done(s)


## From every seat at every other one, in your own hands and in somebody else's.
func test_it_points_at_whoever_its_for() -> void:
	for turned in [PI / 2, PI, -PI / 2]:
		var head: Vector3 = Basis(Vector3.UP, turned) * Heads.HEAD
		for mine in [true, false]:
			var pose: Array = Own.aimed(head, mine)
			var eyes: Vector3 = Own.EYES if mine else Heads.HEAD
			near((head - pose[0]).normalized().dot(pose[1]), 1.0, "right at their head", 0.0001)
			ok(pose[0].distance_to(eyes) < 4.5, "within reach")
			ok((pose[0] - eyes).dot(head - eyes) > 0.0, "in front of them")
			ok(pose[0].y > 3.0, "over the table")
