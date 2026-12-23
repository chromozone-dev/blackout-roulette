## The dice cup in the showcase: the mod's own (modes/liars_dice/table), with somebody's five dice in it.
extends "showcase_exhibit.gd"

const Cup = preload("res://mod/modes/liars_dice/table/cup.gd")
const Die = preload("res://mod/modes/liars_dice/table/die.gd")

const ONE_AT := Vector3(-1.75, 0.24, 0.4) # the loose one

var cup: Cup
var one: Die
var _seed := 3


func build(folder: String) -> bool:
	cup = Cup.new()
	add_child(cup)
	if not cup.build(folder):
		return false
	cup.put([1, 4, 6, 3, 1], _seed)
	one = _die(1, ONE_AT, 0.5)
	return true


func _die(value: int, at: Vector3, turn := 0.0) -> Die:
	var d := Die.new()
	add_child(d)
	d.build(cup._mesh)
	d.position = at
	d.put(value, turn)
	return d


func title() -> String:
	return "LIAR'S DICE"


func hint() -> String:
	return "SPACE SHAKE AND SLAM   P PEEK   R REVEAL   F ROLL ONE   D PUT IT DOWN"


func distance() -> float:
	return 8.0


func place() -> Vector3:
	return Vector3(-5.2, 0, 0.2)


func stage() -> Vector3:
	return Vector3.ZERO


func middle() -> Vector3:
	return Vector3(0.3, 1.1, 0)


func facing() -> float:
	return -0.45


func picked() -> void:
	cup.sounds.set_down(self)


## Only when they're there to be seen.
func status() -> String:
	if cup._off:
		return "   ".join(cup.values.map(func(v): return "WILD" if v == 1 else str(v)))
	return "PEEKING: ONLY FROM THIS SIDE" if cup.peeked > 0.0 else "FIVE DICE. ONES ARE WILD."


func press(key: Key) -> void:
	match key:
		KEY_SPACE:
			_do(roll_again)
		KEY_P:
			rotation.y = 0.0
			_do(cup.lower if cup.peeked > 0.0 else cup.peek)
		KEY_R:
			_do(cup.reveal)
		KEY_F:
			_do(roll_one)
		KEY_D:
			_do(put_one_down)


## One thing at a time.
func _do(what: Callable) -> void:
	busy = true
	await what.call()
	busy = false
	changed.emit()


func roll_again() -> void:
	_seed += 1
	# They're only picked once the old ones are in the cup.
	await cup.shake(randf_range(1.1, 1.6))
	changed.emit()
	cup.put(range(5).map(func(_i): return randi_range(1, 6)), _seed)
	await cup.slam()


func roll_one() -> void:
	cup.sounds.roll(self)
	await one.roll(randi_range(1, 6), ONE_AT + Vector3(-1.6, 1.5, 0.9), ONE_AT, randf() * TAU)


func put_one_down() -> void:
	var up := create_tween()
	up.tween_property(one, "position", ONE_AT + Vector3(0, 0.9, 0), 0.25).set_trans(Tween.TRANS_SINE)
	up.tween_property(one, "position", ONE_AT, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await up.finished
	cup.sounds.set_down(self)


# --- Stills -------------------------------------------------------------------------------------------------------

## The camera, there at once.
func _look(app, from_angle: float, pitch: float, dist: float, at := Vector3(0, 1.1, 0)) -> void:
	rotation.y = from_angle
	app.pitch = pitch
	app.dist = dist
	app.focus = at
	app._cam_dist = dist
	app._cam_focus = at
	await app.wait(0.1)


func stills(app) -> void:
	busy = true
	seed(11)
	var table := deg_to_rad(35) # how the players look at it
	one.hide()
	await _look(app, 0.35, 0.4, 6.0)
	await app.save_still("liars_dice")
	await _look(app, PI + 0.3, 0.4, 6.0)
	await app.save_still("liars_dice_back")
	await _look(app, -1.1, 0.4, 6.0)
	await app.save_still("liars_dice_seam")
	await _inside(app)
	await _faces(app)

	await _look(app, 0.0, table, 6.5, Vector3(0, 0.8, 0))
	await cup.peek()
	changed.emit()
	await app.save_still("liars_dice_peek")
	await _look(app, 0.0, 0.62, 3.6, Vector3(0, 0.35, 0))
	await app.save_still("liars_dice_peek_close")
	await _look(app, PI, table, 6.5, Vector3(0, 0.8, 0))
	await app.save_still("liars_dice_peek_far")
	await _look(app, PI / 2, table, 6.5, Vector3(0, 0.8, 0))
	await app.save_still("liars_dice_peek_side")
	cup.put([0, 0, 0, 0, 0]) # how that looks on the machine of whoever sits there
	await app.wait(0.1)
	await app.save_still("liars_dice_peek_side_unknown")
	cup.put([1, 4, 6, 3, 1])
	await cup.lower()

	await _look(app, 0.0, table, 8.0, Vector3(0.8, 0.8, 0))
	cup.reveal()
	await app.wait(0.24)
	await app.save_still("liars_dice_lifting")
	await app.wait(1.2)
	changed.emit()
	await app.save_still("liars_dice_reveal")
	await _look(app, PI, table, 10.0, Vector3.ZERO)
	await app.save_still("liars_dice_10_units")
	await _look(app, 0.0, table, 10.0, Vector3(0.5, 1.4, 0))
	roll_again()
	await app.wait(0.5)
	await app.save_still("liars_dice_gather")
	await app.wait(0.9)
	await app.save_still("liars_dice_shake")
	await cup.slammed
	await app.save_still("liars_dice_slam")
	await app.wait(0.5)
	one.show()
	roll_one()
	await app.wait(0.2)
	await app.save_still("liars_dice_rolling")
	await app.wait(0.6)


## Mouth to the camera, dice in it.
func _inside(app) -> void:
	await _look(app, 0.0, 0.5, 7.0, Vector3(0, 1.6, 0))
	cup._loose.hide()
	cup._leather.transform = Transform3D(Basis(Vector3.RIGHT, Cup.MOUTH_UP + 0.75), Vector3(0, 1.4, 0))
	await app.wait(0.1)
	await app.save_still("liars_dice_inside")
	cup._loose.show()
	cup.peeked = 0.0


func _faces(app) -> void:
	cup.hide()
	var row := []
	for value in range(1, 7):
		row.append(_die(value, Vector3((value - 3.5) * 0.85, Die.EDGE / 2, 0), 0.25 * sin(value * 2.3)))
	await _look(app, 0.0, 0.75, 5.0, Vector3(0, 0.2, 0))
	await app.save_still("liars_dice_faces")
	await _look(app, 0.0, deg_to_rad(35), 10.0, Vector3(0, 0.2, 0))
	await app.save_still("liars_dice_faces_10_units")
	for d in row:
		d.queue_free()
	cup.show()
