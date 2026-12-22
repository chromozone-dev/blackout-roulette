## The revolver in the showcase: the mod's own (modes/russian_roulette/gun), with the kick, the flash
## and the falling cases around it.
extends "showcase_exhibit.gd"

const Revolver = preload("res://mod/modes/russian_roulette/gun/revolver.gd")

## After a live one: [time, back, muzzle up].
const KICK := [[0.0, 0.0, 0.0], [0.03, 0.55, 0.55], [0.11, 0.5, 0.62], [0.75, 0.0, 0.0]]

var gun: Revolver
var _hand := Node3D.new() # tips the gun: to load it, and as it kicks
var _kicking := -1.0


func build(folder: String) -> bool:
	add_child(_hand)
	gun = Revolver.new()
	_hand.add_child(gun)
	if not gun.build(folder):
		return false
	_build_flash(gun, 1.9, 6.0)
	gun.fired.connect(_on_fired)
	gun.put(randi() % Revolver.CHAMBERS, Revolver.LIVE)
	return true


func title() -> String:
	return "RUSSIAN ROULETTE"


func hint() -> String:
	return "F TRIGGER   C COCK   SPACE OPEN/SHUT   R SPIN   L LOAD   E EJECT   G GAME"


func distance() -> float:
	return 6.4


func place() -> Vector3:
	return Vector3(4.9, 1.6, 0.6)


func stage() -> Vector3:
	return Vector3(0, 2.4, 0.4)


func picked() -> void:
	gun.sounds.play(self, "pick")


## The chambers in the order they'll come up, the one in line with the barrel first.
func status() -> String:
	var row := []
	for i in Revolver.CHAMBERS:
		row.append({Revolver.EMPTY: "-", Revolver.LIVE: "LIVE", Revolver.SPENT: "SPENT"}[gun.chambers[gun.on_top(i)]])
	row[0] = "[ %s ]" % row[0]
	return "   ".join(row)


func press(key: Key) -> void:
	match key:
		KEY_F:
			_do(gun.pull)
		KEY_C:
			_do(gun.let_down if gun.cocked > 0.0 else gun.cock) if not gun.is_open() else null
		KEY_SPACE:
			_do(shut if gun.is_open() else swing_out)
		KEY_R:
			_do(spin)
		KEY_L:
			_do(load_one)
		KEY_E:
			_do(eject)
		KEY_G:
			_do(ritual)


## One thing at a time.
func _do(what: Callable) -> void:
	busy = true
	if gun.is_open() and what == Callable(gun, "pull"):
		await shut()
	await what.call()
	busy = false
	changed.emit()


# --- Moves ----------------------------------------------------------------------------------------------

func _tip(to: Vector3, seconds := 0.25) -> void:
	var tw := create_tween()
	tw.tween_property(_hand, "rotation", to, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func swing_out() -> void:
	_tip(Vector3(0.25, 0, -0.35))
	await gun.swing_out()


func shut() -> void:
	_tip(Vector3.ZERO, 0.2)
	await gun.swing_in()
	changed.emit()


func _need_open() -> void:
	if not gun.is_open():
		await swing_out()
		await get_tree().create_timer(0.15).timeout


func spin() -> void:
	await _need_open()
	await gun.spin(randi_range(16, 27))


func load_one() -> void:
	await _need_open()
	var empty := range(Revolver.CHAMBERS).filter(func(i): return gun.chambers[i] == Revolver.EMPTY)
	if not empty.is_empty():
		await gun.insert(empty[0])


func eject() -> void:
	await _need_open()
	await _tip(Vector3(1.1, 0, -0.35), 0.22) # muzzle up, so they fall
	var n := 0
	for out in await gun.eject():
		var case := MeshInstance3D.new()
		case.mesh = gun._meshes["round" if out[0] == Revolver.LIVE else "spent"]
		get_parent().add_child(case)
		case.global_transform = out[1]
		var land: Vector3 = case.position + global_transform.basis.z * randf_range(0.4, 1.4) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.4, 0.6))
		_toss(case, Vector3(land.x, 0.09, land.z), 1.2, 0.55)
		get_tree().create_timer(0.52 + 0.05 * n).timeout.connect(func(): gun.sounds.drop(self))
		n += 1
	await get_tree().create_timer(0.35).timeout
	await _tip(Vector3(0.25, 0, -0.35), 0.25)


## What a round will start with: empty it, one in, spin it, snap it shut.
func ritual() -> void:
	await _need_open()
	if gun.chambers.any(func(c): return c != Revolver.EMPTY):
		await eject()
	await load_one()
	await get_tree().create_timer(0.35).timeout
	await gun.spin(randi_range(16, 27))
	await get_tree().create_timer(0.1).timeout
	await shut()


func _on_fired(live: bool) -> void:
	changed.emit()
	if live:
		_kicking = 0.0
		_flash_at(Revolver.MUZZLE + Vector3(0, 0, -0.4))


func _process(delta: float) -> void:
	if _kicking < 0.0:
		return
	_kicking += delta
	var t := _kicking
	for i in range(1, KICK.size()):
		if t < KICK[i][0]:
			var k := inverse_lerp(KICK[i - 1][0], KICK[i][0], t)
			_hand.position.z = lerpf(KICK[i - 1][1], KICK[i][1], k)
			_hand.rotation.x = lerpf(KICK[i - 1][2], KICK[i][2], k)
			return
	_hand.position.z = 0.0
	_hand.rotation.x = 0.0
	_kicking = -1.0


func stills(app) -> void:
	await app.wait(1.6)
	await app.save_still("revolver")
	rotation.y = -PI / 2 + 0.2
	await app.wait(0.4)
	await app.save_still("revolver_right")
	rotation.y = PI / 2 - 0.95
	app.pitch = 0.45
	await app.wait(1.2)
	await app.save_still("revolver_behind")
	busy = true
	await swing_out()
	await load_one()
	await load_one()
	changed.emit()
	rotation.y = PI / 2 - 1.35
	app.dist = 5.4
	position.y -= 0.55 # clear of the title
	await app.wait(1.2)
	await app.save_still("revolver_open")
	gun.spin(20)
	await app.wait(0.25)
	await app.save_still("revolver_spinning")
	await app.wait(2.2)
	app.dist = 6.4
	eject()
	await app.wait(0.55)
	await app.save_still("revolver_ejecting")
	await app.wait(1.5)
	await shut()
	position.y += 0.55
	app.pitch = 0.32
	rotation.y = PI / 2 + 0.5
	await gun.cock()
	await app.wait(1.0)
	await app.save_still("revolver_cocked")
	gun.put(gun.on_top(), Revolver.LIVE)
	gun.pull()
	await gun.fired
	await app.save_still("revolver_firing")
	await app.wait(0.06)
	await app.save_still("revolver_kick")
