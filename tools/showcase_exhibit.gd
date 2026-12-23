## Something in the showcase that works: a gun with its own keys. item_showcase.gd shows it and
## passes the keys on. Extend it, and add it to GUNS there.
extends Node3D

signal changed # status() did

const Layers = preload("res://mod/sdk/fx/sound_layers.gd")

var busy := false

var _flash := Node3D.new()


## False if the model can't be loaded. The game's sounds are there by now, if the game is.
func build(_folder: String) -> bool:
	return false


func title() -> String:
	return ""


## The keys, for the line at the bottom.
func hint() -> String:
	return ""


func status() -> String:
	return ""


## How far away the camera stands.
func distance() -> float:
	return 14.0


## Where it hangs in the picture of everything.
func place() -> Vector3:
	return Vector3.ZERO


## And where when it's the one being looked at.
func stage() -> Vector3:
	return place()


## What the camera looks at, from there.
func middle() -> Vector3:
	return Vector3.ZERO


## Turned so its good side shows.
func facing() -> float:
	return PI / 2


## The sound of it being chosen.
func picked() -> void:
	pass


## A key, while it isn't busy.
func press(_key: Key) -> void:
	pass


## Whether a key the showcase has a use for itself (1 to 5: pick an item) is this one's while it's the one being
## looked at, busy or not.
func takes(_key: Key) -> bool:
	return false


## Whether it slowly turns to show itself while nothing happens.
func turns() -> bool:
	return true


## Stills: move it, then `await app.save_still(name)`.
func stills(_app) -> void:
	pass


# --- For all of them ----------------------------------------------------------------------------------

## A muzzle flash `size` across, to be shown with flash().
func _build_flash(parent: Node3D, size: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.omni_range = 14.0
	light.light_energy = energy
	light.light_color = Color(1.0, 0.75, 0.4)
	_flash.add_child(light)
	var fire := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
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
	parent.add_child(_flash)


func _flash_at(at: Vector3, scale_by := 1.0) -> void:
	_flash.position = at
	_flash.scale = Vector3.ONE * scale_by
	_flash.show()
	await get_tree().create_timer(0.06).timeout
	_flash.hide()


## Throws `thing` (already in the scene, where it starts) through the air onto the table `land`s on.
func _toss(thing: Node3D, land: Vector3, high: float, seconds := 0.6) -> void:
	var from := thing.position
	var spin := Vector3(randf_range(6, 9), randf_range(-2, 2), 0)
	var turned := thing.rotation
	var tw := create_tween()
	tw.tween_method(func(t: float):
		thing.position = from.lerp(land, t)
		thing.position.y = lerpf(from.y, land.y, t) + high * t * (1.0 - t)
		thing.rotation = turned + spin * t, 0.0, 1.0, seconds)
	tw.tween_property(thing, "rotation:x", 0.0, 0.05)
	tw.tween_interval(2.5)
	tw.tween_callback(thing.queue_free)
