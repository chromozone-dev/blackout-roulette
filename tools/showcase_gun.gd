## The double barrel in the showcase: the model, hinge and sounds the mod uses, with the timing
## of the game's "user shoot forward". The bang, the handling noise and the falling shells are
## the game's own sounds: they're read from the installed game while this runs, never copied.
## Without the game it works silently.
extends Node3D

signal changed

const Gun = preload("res://mod/mutations/double_barrel/gun/double_barrel_gun.gd")
const Barrels = preload("res://mod/mutations/double_barrel/buckshot/barrels.gd")
const Wav = preload("res://mod/sdk/fx/wav.gd")
const GunSounds = preload("res://mod/mutations/double_barrel/gun/gun_sounds.gd")

const GAME_AUDIO := "res://multiplayer/audio/main audio/"
const FOLEY := "mp_third person user shotgun foley forward.ogg"
const PUMP_STROKES := [[2.25, 2.74078], [2.3, 1.65096], [2.55, 1.651], [2.6, 2.74078]]
const LENGTH := 3.3
const BANG := 1.1            # we start here: before it the player only raises the gun
const EJECTS := 2.3
## Kick, in gun space: [time, back, down, muzzle up].
const KICK := [[0.0, 0.0, 0.0, 0.0], [0.02, -1.796, -0.246, 0.0456], [0.13, -1.796, -0.246, 0.0456], [0.8, 0.0, 0.0, 0.0]]
## Both barrels: the game's kick times double_barrel_gun.gd's, plus some of the camera's shake.
const BOTH_JOLT := 0.05
const OPEN_TILT := 0.42      # the whole gun, muzzle up, while open: the barrels would go through the table
const SAW := 3.94
const MUZZLE := 6.86
## The game's volumes and pitch.
const LIVE_DB := 8.26
const LIVE_PITCH := 1.18
const FOLEY_DB := 1.5
const DROP_DB := 1.25

var busy := false
var pick := Barrels.LEFT
var live := [true, false]
var loaded := [true, true]
var has_game_sounds := false

var _swing_sounds := {}      # gun_sounds.gd's streams, or none without the game
var _game_sounds := {}       # file name -> AudioStream

var _body := Node3D.new()    # kicks
var _moves: Array = []       # [node, its place in gun space]: the barrels and what's on them
var _tips: MeshInstance3D
var _rims: Array = []
var _rim_mesh: Mesh
var _flash := Node3D.new()
var _open := 0.0
var _sawn := false
var _clock := -1.0           # seconds into the shot, or -1
var _kicks := false          # only a live one does
var _both := false           # and both barrels do it harder
var _refill := false         # the last live is out: a fresh pair once this shot is over
var _events: Array = []      # [time, Callable], in order
var _keys: Array = Gun.swing_keys(PUMP_STROKES, LENGTH)
var _swings: Array = Gun.swings(_keys)
var _foley: AudioStreamPlayer2D


## The game's sounds come from `game_exe` (its pack is inside), if there is one.
func build(model: String, game_exe: String) -> bool:
	var parts: Dictionary = Gun.load_parts(model)
	if parts.is_empty():
		return false
	if game_exe != "" and ProjectSettings.load_resource_pack(game_exe, false):
		has_game_sounds = ResourceLoader.exists(GAME_AUDIO + "mp_gun fire0.ogg")
		if has_game_sounds: # now, or the first shot stutters
			var files := [FOLEY]
			for i in 12:
				files.append_array(["mp_gun fire%d.ogg" % i, "mp_shell drop%d.ogg" % i])
			for i in 3:
				files.append("mp_dry fire%d.wav" % i)
			for file in files:
				_game_sounds[file] = load(GAME_AUDIO + file)
	_swing_sounds = GunSounds.load_all(ProjectSettings.globalize_path("res://mod/assets"))
	add_child(_body)
	var up: Transform3D = Gun._upright()
	_part(parts.stock, up)
	_moves.append([_part(parts.barrels, up), up])
	_tips = _part(parts.tips, up)
	_moves.append([_tips, up])
	_rim_mesh = parts.rim
	for i in 2:
		var place := _breech(i)
		_rims.append(_part(_rim_mesh, place))
		_moves.append([_rims[i], place])
	_build_flash()
	_shuffle()
	return true


static func _breech(barrel: int) -> Transform3D:
	return Transform3D(Gun._upright().basis, Vector3(Gun._barrel_x(barrel), Gun.BREECH + 0.004, Gun.AXIS_Z))


func _part(mesh: Mesh, place: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = Gun._upright().affine_inverse() * place
	_body.add_child(part)
	return part


func _build_flash() -> void:
	var light := OmniLight3D.new()
	light.omni_range = 14.0
	light.light_energy = 9.0
	light.light_color = Color(1.0, 0.75, 0.4)
	_flash.add_child(light)
	var fire := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	fire.mesh = quad
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.set_color(0, Color(1.0, 0.9, 0.6, 1.0))
	glow.gradient.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = glow
	fire.material_override = m
	_flash.add_child(fire)
	_flash.hide()
	_body.add_child(_flash)


# --- What you can do with it ---------------------------------------------------------------------

func status() -> String:
	var names := []
	for i in 2:
		names.append("%s: %s" % [["LEFT", "RIGHT"][i], ("LIVE" if live[i] else "BLANK") if loaded[i] else "EMPTY"])
	if pick == Barrels.BOTH:
		return "[ %s     %s ]" % names
	names[pick] = "[ %s ]" % names[pick]
	return "     ".join(names)


## Left, right, then both (while both are loaded), like the wheel in game.
func switch_barrel(step: int) -> void:
	if busy:
		return
	pick = clampi(pick + step, Barrels.LEFT, Barrels.BOTH if loaded[0] and loaded[1] else Barrels.RIGHT)
	_play("shotgun_pick", 0.8)
	changed.emit()


## Like the inverter: with two lives, both barrels go off at once.
func invert() -> void:
	if busy:
		return
	for i in 2:
		if pick in [i, Barrels.BOTH] and loaded[i]:
			live[i] = not live[i]
	changed.emit()


## Break it open or snap it shut by hand.
func work() -> void:
	busy = true
	var opening := _open == 0.0
	_play_swing(opening)
	var from := _open
	var to := 1.0 if opening else 0.0
	var tw := create_tween()
	tw.tween_method(func(x: float): _swing(lerpf(from, to, ease(x, 2.0 if opening else 1.6))), 0.0, 1.0, Gun.SWING)
	await tw.finished
	busy = false


func saw() -> void:
	busy = true
	if _sawn:
		_sawn = false
		_swing(_open)
		_tips.show()
	else:
		_sawn = true
		var tw := create_tween()
		tw.tween_property(_tips, "position:y", _tips.position.y - 5.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_tips, "rotation:x", _tips.rotation.x - 0.25, 0.5)
		await tw.finished
		_tips.hide()
	busy = false


## Bang, then what follows it in game: it breaks open, throws the shells and snaps shut.
func fire() -> void:
	if _open > 0.0:
		await work()
	busy = true
	var fired := range(2).filter(func(i): return loaded[i] and pick in [i, Barrels.BOTH])
	var lives: int = fired.filter(func(i): return live[i]).size()
	_clock = BANG
	_kicks = lives > 0
	_both = fired.size() > 1
	_events = []
	_foley = _play_game(FOLEY, FOLEY_DB, 1.0, BANG)
	if lives > 0:
		var n := randi() % 12
		_play_game("mp_gun fire%d.ogg" % n, LIVE_DB, LIVE_PITCH)
		_show_flash(fired, lives)
		if _both and _swing_sounds.has(GunSounds.THUMP):
			GunSounds.speak(self, _swing_sounds[GunSounds.THUMP], LIVE_DB + Gun.BOTH_THUMP[0], Gun.BOTH_THUMP[1])
		if lives > 1:
			_events.append([BANG + 0.07, func(): _play_game("mp_gun fire%d.ogg" % ((n + 1 + randi() % 11) % 12), LIVE_DB - 2.0, LIVE_PITCH * 0.93)])
	else:
		_play_game("mp_dry fire%d.wav" % (randi() % 3), FOLEY_DB)
	for s in _swings:
		_events.append([s[0], func(): _play_swing(s[1])])
	for k in fired.size():
		var barrel: int = fired[k]
		var was_live: bool = live[barrel]
		_events.append([EJECTS + 0.06 * k, func(): _eject(barrel, was_live)])
		_events.append([EJECTS + 0.06 * k + 0.6, func(): _play_game("mp_shell drop%d.ogg" % (randi() % 12), DROP_DB - k, randf_range(0.9, 1.0) - 0.07 * k)])
	_events.append([2.5, func():
		if not range(2).any(func(i): return loaded[i] and live[i]): # no live left: a fresh pair
			_refill = true
		elif pick == Barrels.BOTH or not loaded[pick]:
			pick = Barrels.LEFT if loaded[0] else Barrels.RIGHT
		changed.emit()])
	_events.append([LENGTH, func():
		_clock = -1.0
		if _refill:
			_refill = false
			await _reload()
		busy = false])
	_events.sort_custom(func(a, b): return a[0] < b[0])


## As on the game's table (table_reload.gd): open, an old blank out, two unmarked shells in, shut.
func _reload() -> void:
	await work()
	busy = true
	for i in 2:
		if loaded[i]:
			_eject(i, live[i])
	for i in 2:
		var shell := _shell(Color(0.2, 0.13, 0.08))
		_body.add_child(shell)
		var rest: Transform3D = _rims[i].transform
		shell.transform = rest
		var back: Vector3 = rest.basis * Vector3(0, 0, 1.5)
		var tw := create_tween()
		tw.tween_method(func(x: float):
			var away := 1.0 - x
			var fall := maxf(away - 0.4, 0.0) / 0.6
			shell.position = rest.origin + back * minf(away / 0.4, 1.0) + Vector3.UP * 2.6 * fall * fall, 0.0, 1.0, 0.5)
		if _swing_sounds.has(GunSounds.INSERT):
			get_tree().create_timer(0.3).timeout.connect(func():
				GunSounds.speak(self, _swing_sounds[GunSounds.INSERT], FOLEY_DB + Gun.SWING_DB + 2.0, randf_range(0.92, 1.0)))
		await tw.finished
		shell.queue_free()
		_rims[i].show()
	_shuffle()
	pick = Barrels.LEFT
	changed.emit()
	await work()


# --- Moving parts ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _clock < 0.0:
		return
	_clock += delta
	_swing(_value(_keys, _clock, 1))
	var t := _clock - BANG
	if _kicks:
		_body.position = Vector3(0, _value(KICK, t, 2), -_value(KICK, t, 1)) # gun space to ours
		_body.rotation.x = _open * OPEN_TILT + _value(KICK, t / (1.3 if _both and t > 0.05 else 1.0), 3) * (1.8 if _both else 1.0)
		if _both and t < 0.45:
			_body.position += Vector3(randf() - 0.5, randf() - 0.5, 0) * BOTH_JOLT * 2.0
	if is_instance_valid(_foley): # the pump's rack, hushed as in game
		var hushed: bool = _swings.any(func(s): return _clock >= s[0] and _clock < s[0] + s[2])
		_foley.volume_db = -80.0 if hushed else FOLEY_DB
	while not _events.is_empty() and _events[0][0] <= _clock:
		_events.pop_front()[1].call()


## `keys` ([[time, ...]]) at `t`, reading `column`.
static func _value(keys: Array, t: float, column: int) -> float:
	for i in range(1, keys.size()):
		if t < keys[i][0]:
			var a: Array = keys[i - 1]
			return lerpf(a[column], keys[i][column], clampf(inverse_lerp(a[0], keys[i][0], t), 0.0, 1.0))
	return keys[-1][column]


func _swing(open: float) -> void:
	_open = open
	_body.rotation.x = open * OPEN_TILT
	for m in _moves:
		if m[0] != _tips or not _sawn:
			m[0].transform = Gun._upright().affine_inverse() * Gun.hinge(open) * m[1]


func _shuffle() -> void:
	loaded = [true, true]
	live = [true, false] if randi() % 2 == 0 else [false, true]
	for rim in _rims:
		rim.show()


func _show_flash(fired: Array, lives: int) -> void:
	var x: float = Gun.CX if fired.size() > 1 else Gun._barrel_x(fired[0])
	_flash.position = Gun._upright().affine_inverse() * Vector3(x, (SAW if _sawn else MUZZLE) + 0.6, Gun.AXIS_Z)
	_flash.scale = Vector3.ONE * (1.35 if lives > 1 else 1.0)
	_flash.show()
	await get_tree().create_timer(0.06).timeout
	_flash.hide()


func _shell(color: Color) -> Node3D:
	var shell := Node3D.new()
	var brass := MeshInstance3D.new()
	brass.mesh = _rim_mesh
	shell.add_child(brass)
	var hull := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.155
	tube.bottom_radius = 0.155
	tube.height = 0.8
	tube.radial_segments = 10
	hull.mesh = tube
	hull.rotation.x = PI / 2
	hull.position.z = -0.7
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	hull.material_override = m
	shell.add_child(hull)
	return shell


## A spent shell: out of the breech, over the shoulder, onto the table.
func _eject(barrel: int, was_live: bool) -> void:
	loaded[barrel] = false
	_rims[barrel].hide()
	var shell := _shell(Color(0.45, 0.03, 0.02) if was_live else Color(0.03, 0.08, 0.45))
	get_parent().add_child(shell)
	shell.global_transform = _rims[barrel].global_transform.orthonormalized()
	shell.visible = visible
	var from := shell.position
	var side := global_transform.basis.x * (1.0 if barrel == Barrels.RIGHT else -0.4)
	var land := from + global_transform.basis.z * 1.6 + side * 1.6
	var spin := Vector3(randf_range(6, 9), randf_range(-2, 2), 0)
	var turned := shell.rotation
	var tw := create_tween()
	tw.tween_method(func(t: float):
		shell.position = from.lerp(land, t)
		shell.position.y = lerpf(from.y, 0.17, t) + 5.0 * t * (1.0 - t)
		shell.rotation = turned + spin * t, 0.0, 1.0, 0.6)
	tw.tween_property(shell, "rotation:x", 0.0, 0.05)
	tw.tween_interval(2.5)
	tw.tween_callback(shell.queue_free)


# --- Sounds ----------------------------------------------------------------------------------------

func _play_swing(opening: bool) -> void:
	if not _swing_sounds.is_empty():
		GunSounds.swing(self, _swing_sounds, opening, FOLEY_DB + Gun.SWING_DB)


## The mod's own.
func _play(file: String, db: float) -> void:
	GunSounds.speak(self, Wav.load_file(ProjectSettings.globalize_path("res://mod/assets/%s.wav" % file)), db)


func _play_game(file: String, db: float, pitch := 1.0, from := 0.0) -> AudioStreamPlayer2D:
	return GunSounds.speak(self, _game_sounds[file], db, pitch, &"Master", from) if has_game_sounds else null
