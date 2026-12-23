## An item with moves of its own (mod/sdk/fx/act.gd) in the showcase: standing on the table, and being used,
## as the game shows it to whoever uses it.
extends "showcase_exhibit.gd"

const Revolver = preload("res://mod/sdk/gun/revolver/revolver.gd")
const LEVEL := 2.6 # the stage's height over the table

var act
var at := Vector3.ZERO    # where it stands in the picture of everything
var label := ""
var about := ""

var _standing: Node3D
var _gun: Revolver
var _light := OmniLight3D.new() # the game lights what's in your hands
var _next := 0 # which result comes next


func build(folder: String) -> bool:
	if not act.build(folder):
		return false
	_standing = act.standing()
	add_child(_standing)
	act.top_level = true # it stays put while this turns
	add_child(act)
	_light.position = Vector3(0.8, 1.6, 3.6)
	_light.omni_range = 7.0
	_light.light_energy = 0.7
	_light.light_color = Color(1.0, 0.9, 0.8)
	_light.hide()
	act.add_child(_light)
	if act.stage() == act.HANDS:
		_gun = Revolver.new()
		act.hold.add_child(_gun)
		_gun.rotation.y = PI / 2
		if not _gun.build(folder):
			return false
		_gun.hide()
		act.gun = _gun
	return true


func title() -> String:
	return label


func hint() -> String:
	return "SPACE USE IT"


func status() -> String:
	return about


func distance() -> float:
	return 4.8


func place() -> Vector3:
	return at


func stage() -> Vector3:
	return Vector3.ZERO


func facing() -> float:
	return 0.0


## The camera looks at the middle of what's standing there, not at its feet.
func middle() -> Vector3:
	return Vector3(0, 0.8, 0)


func press(key: Key) -> void:
	if key == KEY_SPACE:
		var all: Array = act.results()
		_next += 1
		use(all[(_next - 1) % all.size()])


func use(result: Dictionary) -> void:
	busy = true
	var app = get_tree()
	var hands: bool = act.stage() == act.HANDS
	act.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, LEVEL if hands else 0.0, 0))
	_standing.hide()
	_light.visible = hands
	app.yaw = 0.0
	app.pitch = 0.0 if hands else deg_to_rad(35)
	app.focus = act.position if hands else Vector3(0, 0.6, 0)
	app.dist = 5.2 if hands else 7.0
	if _gun != null:
		act.hold.transform = Transform3D(Basis.IDENTITY, Vector3(0.6, -2.6, 0.8))
		_gun.show()
		await act.move(act.hold, Vector3.ZERO, Vector3.ZERO, 0.45)
	await act.use(result)
	if _gun != null:
		await act.move(act.hold, Vector3(0.6, -2.6, 0.8), Vector3.ZERO, 0.4)
		_gun.hide()
	_light.hide()
	_standing.show()
	app.focus = middle()
	app.dist = distance()
	app.pitch = 0.32
	busy = false


func stills(app) -> void:
	busy = true # it doesn't turn by itself
	for view in [["", 0.45], ["_back", 0.45 + PI], ["_side", -1.0]]:
		rotation.y = view[1]
		await app.wait(1.2)
		await app.save_still(String(name) + view[0])
	rotation.y = 0.45
	app.pitch = 1.1
	await app.wait(1.0)
	await app.save_still(String(name) + "_top")
	for i in act.results().size():
		var before: float = 0.45 if act.stage() == act.HANDS else 0.0 # the gun comes up first
		use(act.results()[i])
		var t := 0.0
		for m in act.moments():
			await app.wait(m + before - t)
			t = m + before
			await app.save_still("%s_use%s_%d" % [name, "" if act.results().size() == 1 else str(i + 1), roundi(m * 100.0)])
		while busy:
			await app.process_frame
		busy = true
		await app.wait(0.5)
