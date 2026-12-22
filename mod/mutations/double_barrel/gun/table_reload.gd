## Double Barrel's reload, on the table while everyone watches: the cradle lets go of the barrels,
## the gun breaks open, a blank left over slides out, two shells go in and it snaps shut.
##
## Every machine plays it for itself. The shells are the game's unmarked ones: which barrel the
## live goes in stays a secret. It fits in time the game already spends putting its shell display
## away, so a round is no longer for it.
##
## Lives in the gun's own space (double_barrel_gun.gd), beside the table's gun. While it runs, that
## gun is just the stock and this node carries the barrels.
extends Node3D

const GunSounds = preload("gun_sounds.gd")
const Layers = preload("../../../sdk/fx/sound_layers.gd")

## Seconds after the shell display starts to go down. The turn passes at 1.7.
const OPENS := 0.0
const EMPTIED := 0.18
const LOADS := [0.26, 0.54]
const SHUTS := 1.12
const DONE := 1.4

const PUSH := 0.5            # seconds for a shell to come down and go in
const DROP := 0.6            # how much of that is coming down
const PULL := 0.22           # and for an old one to get out of the way
const FROM := Vector3(0, -1.5, 0) # where it comes from: behind the breech...
const ABOVE := 2.6           # ...and this far over the table
const INSERT_AT := 0.3       # its sound starts this long after it does
const INSERT_DB := 2.0

var gun                      # double_barrel_gun.gd
var body: MeshInstance3D     # the table's gun
var whole: Mesh
var stock: Mesh
var clamp_arm: AnimationPlayer # the cradle's, on the barrels
var tips_holder: Node3D      # the game hides, shows and fades what's on it
var speaker: AudioStreamPlayer2D
var running := false

var _tips_rest: Transform3D
var _tips_parent: Transform3D # its parent, in gun space
var _shells: Array = []      # the two that go in...
var _old: Array = []         # ...and the ones that were still there: both can be on the move at once
var _shell_rest: Array = []


## `shell`: {mesh, rest: its place in the left barrel in gun space, brass, look}.
func build(barrels: Mesh, tips_parent: Transform3D, shell: Dictionary) -> void:
	_tips_rest = tips_holder.transform
	_tips_parent = tips_parent
	var b := MeshInstance3D.new()
	b.mesh = barrels
	b.layers = body.layers
	add_child(b)
	for i in 2:
		_shell_rest.append(Transform3D(Basis.IDENTITY, Vector3(gun._barrel_x(i) - gun._barrel_x(0), 0, 0)) * shell.rest)
		for row in [_shells, _old]:
			var s := MeshInstance3D.new()
			s.mesh = shell.mesh
			s.layers = body.layers
			s.set_surface_override_material(0, shell.brass)
			s.set_surface_override_material(1, shell.look)
			s.visible = false
			add_child(s)
			row.append(s)
	visible = false


## `left_over`: which barrels still hold a shell from the last load (blanks: a live would have kept
## the gun from reloading). `look`: what an unmarked shell and a blank look like right now.
func play(left_over: Array, unmarked: Material, blank: Material, sounds: Dictionary, volume_db: float) -> void:
	if running:
		return
	running = true
	body.mesh = stock
	visible = true
	var up := (global_transform.basis.inverse() * Vector3.UP).normalized() * ABOVE
	for i in 2:
		_shells[i].visible = false
		_shells[i].transform = _shell_rest[i]
		_shells[i].set_surface_override_material(1, unmarked)
		_old[i].visible = left_over[i]
		_old[i].transform = _shell_rest[i]
		_old[i].transparency = 0.0
		_old[i].set_surface_override_material(1, blank)
	_clamp("unlock")
	_swing(0.0)
	_later(OPENS, func(): _turn(true, sounds, volume_db))
	_later(EMPTIED, func():
		for i in 2:
			if left_over[i]:
				_slide(_old[i], _shell_rest[i], up, false))
	for k in 2:
		_later(LOADS[k], func():
			_shells[k].visible = true
			_slide(_shells[k], _shell_rest[k], up, true))
		_later(LOADS[k] + INSERT_AT, func():
			if sounds.has(GunSounds.INSERT):
				Layers.speak(self, sounds[GunSounds.INSERT], volume_db + INSERT_DB, randf_range(0.92, 1.0), speaker.bus))
	_later(SHUTS, func(): _turn(false, sounds, volume_db))
	_later(DONE, stop)


## Back to one gun, lying shut in its cradle.
func stop() -> void:
	if not running:
		return
	running = false
	visible = false
	if is_instance_valid(body):
		body.mesh = whole
	if is_instance_valid(tips_holder):
		tips_holder.transform = _tips_rest
	_clamp("lock")


func _later(seconds: float, what: Callable) -> void:
	var t := create_tween()
	t.tween_interval(seconds)
	t.tween_callback(func():
		if running:
			what.call())


func _clamp(how: String) -> void:
	if is_instance_valid(clamp_arm):
		clamp_arm.play(how)


func _turn(opening: bool, sounds: Dictionary, volume_db: float) -> void:
	if not sounds.is_empty():
		GunSounds.swing(self, sounds, opening, volume_db, speaker.bus)
	var t := create_tween()
	t.tween_method(func(x: float):
		if running:
			_swing(ease(x, 2.0) if opening else 1.0 - ease(x, 1.6)), 0.0, 1.0, gun.SWING)


func _swing(open: float) -> void:
	transform = gun.hinge(open)
	tips_holder.transform = _tips_parent.affine_inverse() * transform * _tips_parent * _tips_rest


## Down to the breech, then straight in; or the same way back out.
func _slide(s: MeshInstance3D, rest: Transform3D, up: Vector3, goes_in: bool) -> void:
	var t := create_tween()
	t.tween_method(func(x: float):
		var away := 1.0 - x if goes_in else x
		var fall := maxf(away - 1.0 + DROP, 0.0) / DROP
		s.position = rest.origin + FROM * minf(away / (1.0 - DROP), 1.0) + up * fall * fall
		s.transparency = clampf((away - 0.85) / 0.15, 0.0, 1.0), 0.0, 1.0, PUSH if goes_in else PULL)
	if not goes_in:
		t.tween_callback(s.hide)
