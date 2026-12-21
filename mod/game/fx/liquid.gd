## Sloshing liquid for any container mesh (the Moonshine jar today; shots and bottles later).
##
## Give the container's MeshInstance3D one with `Liquid.new().pour_into(mesh_instance, ...)`. The
## mesh needs a surface whose material is named "liquid" (in Blender: a material called
## "liquid") that fills the whole inside of the container. Every frame this node:
##   1. watches how the container moves and swings a spring with it (core/liquid_math.gd),
##   2. finds the surface plane that keeps `fill` of the container full at the current tilt,
##   3. hands that plane to the liquid's shader, which cuts the mesh off above it and paints
##      the inside faces you see through the cut as the flat top of the liquid.
## Animate `fill` (0..1) to drink or pour. Every player runs this locally from the animations
## they already play, so nothing goes over the network.
extends Node

const LiquidMath = preload("../../core/liquid_math.gd")

const SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec3 body_color : source_color = vec3(0.86, 0.79, 0.55);
uniform vec3 top_color : source_color = vec3(0.97, 0.92, 0.74);
uniform float opacity : hint_range(0.0, 1.0) = 0.82;
uniform float roughness : hint_range(0.0, 1.0) = 0.12;
// A little light of its own, so the liquid still reads where the game's lighting is a single
// dim backlight (first-person props).
uniform float glow : hint_range(0.0, 1.0) = 0.04;
// The surface, in the mesh's local space: liquid where dot(p, plane.xyz) <= plane.w.
uniform vec4 plane = vec4(0.0, 1.0, 0.0, 0.0);
// Small travelling ripples on top of the lean, in local units.
uniform float ripple = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(plane.xyz);
	float wave = ripple * sin(dot(local_pos.xz, vec2(9.0, 6.0)) + TIME * 11.0)
			+ ripple * 0.6 * sin(dot(local_pos.xz, vec2(-5.0, 8.0)) - TIME * 7.0);
	if (dot(local_pos, n) > plane.w / length(plane.xyz) + wave) {
		discard;
	}
	ROUGHNESS = roughness;
	SPECULAR = 0.6;
	ALPHA = opacity;
	if (FRONT_FACING) {
		ALBEDO = body_color;
		EMISSION = body_color * glow;
	} else {
		// An inside face seen through the cut: that's the top of the liquid. Light it as a
		// surface facing out of the liquid.
		ALBEDO = top_color;
		EMISSION = top_color * glow;
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	}
}
"""

static var _shader: Shader
## Profiling (test mode logs it): microseconds spent in every liquid's _process, and how many
## of those calls did real work.
static var busy_usec := 0
static var busy_updates := 0
## Testing (--blackout-liquid-swatches): [body, top] colour pairs dealt out one per new liquid,
## to compare candidates side by side in the real game's lighting.
static var test_palette: Array = []
static var _test_dealt := 0

## How full (0..1 of the container's height-ish volume). Animate it.
@export var fill := 0.7
## Feel. gravity: bigger = less lean for the same shove. stiffness: sway speed. damping: how
## fast it settles. ripple_gain: ripples per unit of sway speed.
@export var gravity := 150.0
@export var stiffness := 250.0
@export var damping := 4.5
@export var max_tilt := 0.6
@export var ripple_gain := 0.012
@export var max_ripple := 0.05

var _mesh_instance: MeshInstance3D
var _material: ShaderMaterial
var _samples := PackedVector3Array()
var _centre := Vector3.ZERO
var _tilt := Vector2.ZERO
var _speed := Vector2.ZERO
var _last_pos := Vector3.ZERO
var _last_vel := Vector3.ZERO
var _accel := Vector3.ZERO
var _primed := false
var _last_fill := -1.0
var _last_basis := Basis()


## The liquid's material, shared as a template (each container gets its own copy).
static func material(body: Color, top: Color, opacity: float = 0.82) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.resource_name = "liquid"
	# Colors, not Vector3s: only a Color gets converted from sRGB to the linear values a
	# source_color uniform expects. A Vector3 skips that and renders far lighter (milky white).
	m.set_shader_parameter("body_color", body)
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("opacity", opacity)
	return m


## Puts `template` on the container's surface named "liquid" and adds this node under it:
##   Liquid.new().pour_into(jar_mesh_instance, Liquid.material(...), 0.7)
## `owner_node` is for containers inside a scene you'll pack. False if the mesh has no liquid.
func pour_into(container: MeshInstance3D, template: ShaderMaterial, fill_amount: float, owner_node: Node = null) -> bool:
	var surface := liquid_surface(container.mesh)
	if surface < 0 or container.get_node_or_null("liquid") != null:
		queue_free() # not needed: no liquid surface, or this container already has one
		return surface >= 0
	name = "liquid"
	fill = fill_amount
	container.set_surface_override_material(surface, template)
	container.add_child(self)
	if owner_node != null:
		owner = owner_node
	return true


static func liquid_surface(mesh: Mesh) -> int:
	if mesh == null:
		return -1
	for i in mesh.get_surface_count():
		var m = mesh.surface_get_material(i)
		if m != null and m.resource_name == "liquid":
			return i
	return -1


func _ready() -> void:
	_mesh_instance = get_parent() as MeshInstance3D
	if _mesh_instance == null or _mesh_instance.mesh == null:
		set_process(false)
		return
	var surface := liquid_surface(_mesh_instance.mesh)
	if surface < 0:
		set_process(false)
		return
	var shared = _mesh_instance.get_surface_override_material(surface)
	if not shared is ShaderMaterial:
		set_process(false)
		return
	# Every container sloshes on its own: its own copy of the material.
	_material = shared.duplicate()
	_mesh_instance.set_surface_override_material(surface, _material)
	if not test_palette.is_empty():
		var pair: Array = test_palette[_test_dealt % test_palette.size()]
		_test_dealt += 1
		_material.set_shader_parameter("body_color", pair[0])
		_material.set_shader_parameter("top_color", pair[1])
	var verts: PackedVector3Array = _mesh_instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	_samples = LiquidMath.container_samples(box)
	_centre = box.get_center()
	_update_plane(true)


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(delta)
	busy_usec += Time.get_ticks_usec() - t0


func _step(delta: float) -> void:
	if not _mesh_instance.is_visible_in_tree():
		_primed = false
		return
	var xf := _mesh_instance.global_transform
	var pos := xf * _centre
	if not _primed:
		_primed = true
		_last_pos = pos
		_last_vel = Vector3.ZERO
		_accel = Vector3.ZERO
		_tilt = Vector2.ZERO
		_speed = Vector2.ZERO
		_update_plane(true)
		return
	var dt := clampf(delta, 0.001, 0.1)
	var vel := (pos - _last_pos) / dt
	var acc := (vel - _last_vel) / dt
	_last_pos = pos
	_last_vel = vel
	# Frame-to-frame acceleration is jittery; smooth it, and ignore teleports.
	if acc.length() > 4000.0:
		acc = Vector3.ZERO
	_accel = _accel.lerp(acc, clampf(dt * 25.0, 0.0, 1.0))
	var resting := _accel.length() < 0.5 and _speed.length() < 0.01 and _tilt.length() < 0.002
	if resting and is_equal_approx(fill, _last_fill) and xf.basis.is_equal_approx(_last_basis):
		return # a jar sitting on the table: nothing to do
	# Sub-step so a slow frame can't blow up the spring.
	var steps := ceili(dt / (1.0 / 60.0))
	for i in steps:
		var r: Array = LiquidMath.sway(_tilt, _speed, _accel, dt / steps, gravity, stiffness, damping, max_tilt)
		_tilt = r[0]
		_speed = r[1]
	busy_updates += 1
	_update_plane(false)


func _update_plane(force: bool) -> void:
	if _material == null:
		return
	var basis := _mesh_instance.global_transform.basis if _mesh_instance.is_inside_tree() else _mesh_instance.transform.basis
	var world_n := Vector3(_tilt.x, 1.0, _tilt.y).normalized()
	var n := LiquidMath.local_normal(basis, world_n)
	var offset := LiquidMath.surface_offset(_samples, n, fill)
	_material.set_shader_parameter("plane", Vector4(n.x, n.y, n.z, offset))
	_material.set_shader_parameter("ripple", minf(_speed.length() * ripple_gain, max_ripple))
	_last_fill = fill
	_last_basis = basis
