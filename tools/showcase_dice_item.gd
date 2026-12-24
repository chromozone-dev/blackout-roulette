## One of Liar's Dice's items (mod/modes/liars_dice/items) in the showcase: standing on the table, and being used at a
## cup, as whoever uses it sees it and as the others do.
extends "showcase_exhibit.gd"

const Catalog = preload("res://mod/modes/liars_dice/items/catalog.gd")
const Cup = preload("res://mod/modes/liars_dice/table/cup.gd")

## Where it is in the picture of everything (x), and how high up the camera looks and from how far when it's the one.
const VIEWS := {"peephole": [0.0, 0.8, 5.2], "rabbits_foot": [-2.6, 0.2, 4.0], "pliers": [2.6, 0.2, 4.0]}
## Where the others look from: next to them, and across.
const THEIR_EYES := {"side": Vector3(6.6, 5.0, 2.2), "across": Vector3(0.4, 4.9, -6.6)}

var act
var spec := {}
var cup: Cup

var _standing: Node3D
var _light := OmniLight3D.new() # the game lights what's right in front of you
var _fly: Tween


func build(folder: String) -> bool:
	for item in Catalog.CATALOG:
		if item.key == String(name):
			spec = item
	var script = load("res://mod/modes/liars_dice/items/%s.gd" % name)
	act = script.new() if script != null and script.can_instantiate() else null
	if act == null or not act.build(folder):
		return false
	_standing = act.standing()
	add_child(_standing)
	act.top_level = true
	add_child(act)
	cup = Cup.new()
	act.add_child(cup)
	if not cup.build(folder):
		return false
	cup.hide()
	act.cup = cup
	_light.omni_range = 9.0
	_light.light_energy = 0.55
	_light.light_color = Color(1.0, 0.9, 0.8)
	_light.hide()
	act.add_child(_light)
	act.look.connect(func(eye, at, fov): _go(act.global_transform * act.side() * eye, act.global_transform * act.side() * at, fov, 0.45))
	act.looked.connect(func(): _go(act.global_transform * act.side() * Vector3(0.7, 3.4, 7.4), act.global_transform * Vector3(0, 1.0, 0), 42.0, 0.35))
	return true


func title() -> String:
	return spec.name


func hint() -> String:
	return "SPACE USE IT   V AS THE OTHERS SEE IT"


func status() -> String:
	return spec.description


func distance() -> float:
	return VIEWS[String(name)][2]


func place() -> Vector3:
	return Vector3(VIEWS[String(name)][0], 0, 4.3)


func stage() -> Vector3:
	return Vector3.ZERO


func facing() -> float:
	return 0.0


func middle() -> Vector3:
	return Vector3(0, VIEWS[String(name)][1], 0)


func press(key: Key) -> void:
	if key == KEY_SPACE:
		use(act.results()[0], "")
	elif key == KEY_V:
		use(act.results()[1], "side")


## `eyes`: whose, "" for whoever uses it.
func use(result: Dictionary, eyes: String) -> void:
	busy = true
	# Whoever uses it is on this side of the table, whoever's cup it is.
	var theirs := spec.has("picks")
	act.global_transform = Transform3D(Basis(Vector3.UP, PI if theirs else 0.0), Vector3.ZERO)
	act.from = Vector3(0, 0, -7.0 if theirs else 7.0)
	_standing.hide()
	cup.show()
	cup.put([0, 0, 0, 0, 0], 7)
	act.prepare(result)
	_light.position = act.side() * Vector3(1.0, 3.2, 4.4)
	_light.show()
	if eyes != "":
		_go(THEIR_EYES[eyes], Vector3(0, 2.0, 0.3), 46.0, 0.3)
	else:
		_go(Vector3(0.7, 3.4, 7.4), Vector3(0, 1.0, 0), 42.0, 0.3)
	await wait(0.45)
	await act.use(result)
	await wait(0.4)
	_light.hide()
	act.tidy()
	cup.hide()
	_standing.show()
	_put_camera([middle(), distance(), 0.0, 0.32, 40.0], 0.3) # focus, distance, yaw, pitch, field of view
	busy = false


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The showcase's camera goes around a point: from this place to that.
func _go(eye: Vector3, at: Vector3, fov: float, seconds: float) -> void:
	var off := eye - at
	_put_camera([at, off.length(), atan2(off.x, off.z), asin(off.y / off.length()), fov], seconds)


func _put_camera(to: Array, seconds: float) -> void:
	var app = get_tree()
	if _fly != null:
		_fly.kill()
	var was := [app._cam_focus, app._cam_dist, app.yaw, app.pitch, app.cam.fov]
	was[2] = to[2] + wrapf(was[2] - to[2], -PI, PI)
	_fly = create_tween()
	_fly.tween_method(func(k: float):
		app.focus = was[0].lerp(to[0], k)
		app.dist = lerpf(was[1], to[1], k)
		app._cam_focus = app.focus
		app._cam_dist = app.dist
		app.yaw = lerpf(was[2], to[2], k)
		app.pitch = lerpf(was[3], to[3], k)
		app.cam.fov = lerpf(was[4], to[4], k), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- Stills -------------------------------------------------------------------------------------------------------

func stills(app) -> void:
	busy = true
	for view in [["", 0.45], ["_back", 0.45 + PI], ["_side", -1.0]]:
		rotation.y = view[1]
		await app.wait(0.8)
		await app.save_still(String(name) + view[0])
		if app._only() == "": # with everything else one is enough
			busy = false
			return
	rotation.y = 0.45
	app.pitch = 1.1
	await app.wait(0.5)
	await app.save_still(String(name) + "_top")
	rotation.y = 0.0
	for seen in [["use", 0, ""], ["others", 1, "side"], ["across", 1, "across"]]:
		var t := 0.0
		use(act.results()[seen[1]], seen[2])
		for m in act.moments():
			await app.wait(m + 0.45 - t)
			t = m + 0.45
			await app.save_still("%s_%s_%d" % [name, seen[0], roundi(m * 100.0)])
		while busy:
			await app.process_frame
		busy = true
