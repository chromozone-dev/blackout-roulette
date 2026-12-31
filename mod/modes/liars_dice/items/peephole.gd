## The Peephole: a piece of somebody's front door with the viewer still in it. It's held against someone else's cup,
## and whoever looks through it sees one of the dice in there. Everyone sees who's looking, and where.
## assets/src/peephole_model.py makes the model; the sizes here are the same.
##
## result: {mine, value: what the die shows (only if it's yours to know)}. The one it is lies somewhere under the cup:
## which of them says something about the others, so nobody's told.
extends "cup_act.gd"

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"

const LIFT := I + "mp_pick up item id 2 magnifier.ogg"
const DOWN := I + "mp_place down item id 2 magnifier.ogg"
const SAW := I + "mp_pick up item id 1 handsaw.ogg"

const MIDDLE := Vector3(0, 0.8, 0)      # of the wood, where a hand holds it
const EYE := Vector3(0, 0.62, 0)        # the viewer goes through here, along Z
const LENS := 0.3                       # how far it sticks out in front: that end is held against the cup
const INNER := 0.24                     # and behind, where you look into it
const HINGE := Vector3(0, 0.92, -0.252) # the cover hangs here
const OPEN := deg_to_rad(128)

const HIGH := 1.5                       # where on the cup
const AWAY := Vector3(1.9, -0.9, 6.0)
const SHOWN := Vector3(0.55, 1.75, 3.3)
const BEFORE := 0.42                    # how far off the leather it stops first

const SEES := 1.55                      # seconds, the die is sharp
const WINDOW := 176                     # pixels across: as coarse as everything else

var _barrel: Node3D
var _cover: Node3D
var _picture := MeshInstance3D.new()    # what's in the lens
var _through := SubViewport.new()       # and where that comes from: a camera under the cup
var _camera := Camera3D.new()
var _lamp := OmniLight3D.new()


func model() -> String:
	return "peephole.glb"


##   in, away  wood and brass in someone's hand       against  the lens meets the leather
##   open, shut  the cover                            focus    the barrel turns in its thread
func sounds() -> Dictionary:
	return {
		"in": [[0.0, LIFT, 0.0, 0.3, 0.85, 6.0], [0.05, I + "mp_place down item id 4 cigarettes.ogg", 0.04, 0.16, 0.7, 0.0]],
		"against": [[0.0, DOWN, 0.005, 0.09, 0.78, -1.0], [0.0, A + "check item_place down.ogg", 0.018, 0.12, 0.85, 11.0]],
		"open": [[0.0, M + "mp_centerpiece latch open.ogg", 0.008, 0.06, 1.0, 5.0], [0.1, M + "mp_centerpiece latch open.ogg", 0.2, 0.07, 1.1, 2.0]],
		"focus": [[0.0, SAW, 0.03, 0.2, 0.8, 5.0], [0.12, A + "pick up magnifier.ogg", 0.17, 0.09, 1.1, 0.0], [0.3, SAW, 0.18, 0.12, 0.85, 8.0]],
		"shut": [[0.0, M + "mp_centerpiece latch open.ogg", 0.12, 0.05, 0.9, 4.0], [0.0, DOWN, 0.005, 0.05, 1.5, -5.0]],
		"off": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.04, 0.12, 0.6, 2.0], [0.0, A + "check item_pickup.ogg", 0.0, 0.2, 0.85, 9.0]],
		"away": [[0.0, LIFT, 0.0, 0.3, 0.75, 4.0]],
	}


func seconds() -> float:
	return 5.1


func moments() -> Array:
	return [0.4, 0.85, 1.25, 1.75, 2.8, 4.5]


func results() -> Array:
	return [{"mine": true, "value": 5}, {"mine": false}]


func assemble() -> void:
	for name in parts:
		add(prop, name).position -= MIDDLE
	_barrel = prop.get_node("barrel")
	_cover = prop.get_node("cover")
	_build_picture()


func _build_picture() -> void:
	_through.size = Vector2i(WINDOW, WINDOW)
	_through.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_through)
	_camera.fov = 58.0
	_camera.near = 0.02
	_camera.far = 6.0
	_camera.environment = Environment.new() # the game grades it when it draws the lens, once is enough
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = Color.BLACK
	_through.add_child(_camera)
	_lamp.omni_range = 1.5
	_lamp.omni_attenuation = 1.4
	_lamp.light_color = Color(1.0, 0.9, 0.74)
	_lamp.light_energy = 0.0
	add_child(_lamp)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.45
	_picture.mesh = quad
	_picture.position = EYE - MIDDLE + Vector3(0, 0, -(INNER - 0.027))
	_picture.rotation.y = PI
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D picture : source_color, filter_nearest;
uniform float blur = 1.0;
uniform float bright = 0.0;
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	if (r > 1.0) { discard; }
	at *= mix(0.6, 1.0, r * r); // the middle bulges, like in any door
	vec3 c = vec3(0.0);
	for (int i = 0; i < 30; i++) {
		float a = float(i) * 2.4;
		c += texture(picture, (at + vec2(cos(a), sin(a)) * blur * 0.22 * sqrt(float(i) / 30.0)) * 0.5 + 0.5).rgb;
	}
	ALBEDO = c / 30.0 * bright * smoothstep(1.0, 0.7, r);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("picture", _through.get_texture())
	_picture.material_override = material
	_picture.hide()
	prop.add_child(_picture)


func use(result: Dictionary) -> void:
	var mine: bool = result.get("mine", false)
	_barrel.rotation.z = 0.0
	_cover.rotation.z = 0.0
	prop.transform = there(AWAY, Vector3(0.2, 0.5, 0.3))
	prop.show()
	if mine:
		look.emit(Vector3(0.7, 3.1, 7.0), Vector3(0, 1.4, 0.6), FOV)
	sound("in")
	# The number first, and it turns over on its way to the cup.
	await bring(prop, SHOWN, Vector3(0.1, -0.25, 0.06), 0.5, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await wait(0.12)
	await bring(prop, _held(BEFORE), Vector3(0, PI, 0.05), 0.42)
	await bring(prop, _held(0.0), Vector3(0, PI, 0.0), 0.14, Tween.TRANS_QUAD, Tween.EASE_IN)
	sound("against")
	_nudge()
	if mine:
		var eye := _held(0.0) + _turned(EYE - MIDDLE) + Vector3(0, 0, INNER)
		look.emit(eye + Vector3(0, 0.0, 0.8), eye, FOV)
	await wait(0.2)
	sound("open")
	create_tween().tween_property(_cover, "rotation:z", OPEN, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if mine:
		_look_in(int(result.get("value", 0)))
	await wait(0.34)
	# A turn to get it sharp.
	sound("focus")
	var focus := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	focus.tween_property(_barrel, "rotation:z", 0.9, 0.45)
	focus.tween_method(func(b: float): _picture.material_override.set_shader_parameter("blur", b), 1.0, 0.0, 0.45)
	await focus.finished
	await wait(SEES)
	create_tween().tween_property(_cover, "rotation:z", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wait(0.13)
	sound("shut")
	if mine:
		_look_away()
		looked.emit()
	await wait(0.1)
	sound("off")
	await bring(prop, _held(0.5), Vector3(0.1, PI, 0.08), 0.24, Tween.TRANS_QUAD, Tween.EASE_OUT)
	sound("away")
	await bring(prop, AWAY, Vector3(0.4, PI + 0.7, 0.4), 0.42, Tween.TRANS_QUAD, Tween.EASE_IN)
	prop.hide()


## Its middle when the lens is `off` from the leather, and it's turned around: the number to the cup.
func _held(off: float) -> Vector3:
	return Vector3(0, HIGH, wall(HIGH) + 0.012 + off + LENS) - _turned(EYE - MIDDLE)


static func _turned(at: Vector3) -> Vector3:
	return Basis(Vector3.UP, PI) * at


## The cup gives a little.
func _nudge() -> void:
	var body := cup.body()
	var home := body.transform
	var away := side().basis * Vector3(-0.03, 0, 0)
	var tw := create_tween()
	tw.tween_method(func(k: float): body.transform = Transform3D(Basis(away.normalized(), 0.035 * sin(k * PI)), Vector3.ZERO) * home, 0.0, 1.0, 0.16)
	tw.tween_callback(func(): body.transform = home)


## One die, seen from just inside the leather. The cup has it at one of its places, the rest are left out: nobody here
## knows them. Only on the machine of whoever looks: on its owner's, the cup has their own dice in it.
func _look_in(value: int) -> void:
	var values := []
	values.resize(maxi(cup.dice.size(), 1))
	values.fill(0)
	var which := randi() % values.size()
	values[which] = value
	cup.put(values)
	var die: Vector3 = cup.dice[which].position
	var eye := there(Vector3(0, 1.75, 0.55)).origin
	_camera.global_transform = global_transform * Transform3D(Basis.IDENTITY, eye).looking_at(die, side().basis * Vector3.FORWARD)
	_lamp.position = die + Vector3(0, 1.0, 0) + side().basis * Vector3(0.35, 0, 0.3)
	_lamp.light_energy = 0.9
	_through.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_picture.material_override.set_shader_parameter("blur", 1.0)
	_picture.material_override.set_shader_parameter("bright", 0.0)
	_picture.show()
	create_tween().tween_method(func(b: float): _picture.material_override.set_shader_parameter("bright", b), 0.0, 1.0, 0.3)


func _look_away() -> void:
	_picture.hide()
	_lamp.light_energy = 0.0
	_through.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cup.put(cup.values.map(func(_v): return 0))
