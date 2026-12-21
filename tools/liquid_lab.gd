## Liquid lab: renders a container with the mod's sloshing liquid (mod/game/fx/liquid.gd) close
## up, outside the game, so the look and the feel can be tuned fast. Run with ./tools/liquid-lab.ps1.
## Writes frames to .tools/liquid_lab/<scenario>_NNN.png.
##
## Scenarios: shake (slide left and right, stop, watch it settle), tip (lean the jar over and
## back), drink (tip to the lips while `fill` drains, like the first-person animation), swatch
## (the LIQUID_SWATCHES colours side by side, to pick one).
##
## The lighting copies the game's camera (read from the game with --blackout-dump-env): ACES
## tone mapping clipped at white 1.0, brightness x1.49, contrast 0.85, saturation 0.3, no
## ambient light, then 8 levels per colour channel. That grading eats colour: pick colours here,
## not in Blender.
extends SceneTree

const Liquid = preload("res://mod/game/fx/liquid.gd")

const FPS := 30.0
const LIQUID_SWATCHES := [
	[Color(0.85, 0.5, 0.12), Color(0.95, 0.68, 0.25)],
	[Color(0.62, 0.26, 0.03), Color(0.78, 0.4, 0.08)],
	[Color(0.5, 0.17, 0.02), Color(0.66, 0.28, 0.05)],
	[Color(0.4, 0.12, 0.01), Color(0.55, 0.2, 0.03)],
	[Color(0.3, 0.08, 0.01), Color(0.45, 0.15, 0.02)],
]
const SIZE := Vector2i(360, 360)

var jar: MeshInstance3D
var liquid
var out_dir := ""


func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://.tools/liquid_lab")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = SIZE
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.015, 0.012)
	env.environment.ambient_light_energy = 0.0
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.tonemap_white = 1.0
	env.environment.adjustment_enabled = true
	env.environment.adjustment_brightness = 1.49
	env.environment.adjustment_contrast = 0.85
	env.environment.adjustment_saturation = 0.3
	world.add_child(env)
	var key := OmniLight3D.new() # the game's lamps are warm
	key.position = Vector3(2.5, 3.0, 3.0)
	key.omni_range = 12.0
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.85, 0.7)
	world.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.5, 1.0, -2.0)
	rim.omni_range = 8.0
	rim.light_energy = 0.8
	world.add_child(rim)
	var post := CanvasLayer.new()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
void fragment() { COLOR = vec4(floor(texture(screen, SCREEN_UV).rgb * 8.0) / 8.0, 1.0); }
"""
	var pm := ShaderMaterial.new()
	pm.shader = sh
	rect.material = pm
	post.add_child(rect)
	root.add_child(post)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.6, 4.2)
	cam.fov = 45
	world.add_child(cam)
	cam.look_at(Vector3(0, 0, 0))

	var mesh := _load_jar(ProjectSettings.globalize_path("res://mod/assets/moonshine.glb"))
	jar = MeshInstance3D.new()
	jar.mesh = mesh
	world.add_child(jar)
	var mat: ShaderMaterial = Liquid.material(Color(0.62, 0.26, 0.03), Color(0.78, 0.4, 0.08))
	mat.render_priority = -1
	liquid = Liquid.new()
	liquid.pour_into(jar, mat, 0.82)
	await process_frame

	var only := OS.get_cmdline_user_args()
	if "swatch" in only:
		await _swatch(world, mesh)
	for scenario in ["shake", "tip", "drink"]:
		if only.is_empty() or scenario in only:
			await _scenario(scenario)
	quit()


func _swatch(world: Node3D, mesh: Mesh) -> void:
	jar.visible = false
	var n := LIQUID_SWATCHES.size()
	for i in n:
		var j := MeshInstance3D.new()
		j.mesh = mesh
		j.scale = Vector3.ONE * 0.5
		j.position = Vector3((i - (n - 1) / 2.0) * 0.72, -0.2, 0)
		j.rotation = Vector3(0.25, 0, 0)
		world.add_child(j)
		var m: ShaderMaterial = Liquid.material(LIQUID_SWATCHES[i][0], LIQUID_SWATCHES[i][1])
		m.render_priority = -1
		Liquid.new().pour_into(j, m, 0.82)
	await _frames("swatch", 3, func(_t): pass)
	jar.visible = true


func _scenario(name: String) -> void:
	jar.transform = Transform3D()
	liquid.fill = 0.82
	await _frames(name, 6, func(_t): pass) # settle
	match name:
		"shake":
			await _frames(name, 54, func(t: float):
				var x := 0.0
				if t < 0.9:
					x = 0.55 * sin(t * TAU / 0.45)
				jar.position = Vector3(x, 0, 0))
		"tip":
			await _frames(name, 54, func(t: float):
				var a := 0.0
				if t < 0.6:
					a = t / 0.6 * 1.1
				elif t < 1.0:
					a = 1.1
				elif t < 1.4:
					a = 1.1 * (1.0 - (t - 1.0) / 0.4)
				jar.rotation = Vector3(0, 0, a))
		"drink":
			await _frames(name, 60, func(t: float):
				var a := clampf(t / 0.7, 0.0, 1.0) * 1.9
				if t > 1.4:
					a = 1.9 * (1.0 - clampf((t - 1.4) / 0.5, 0.0, 1.0))
				jar.rotation = Vector3(0, 0, a)
				jar.position = Vector3(0, 0.3 * sin(minf(t, 1.4) / 1.4 * PI), 0)
				liquid.fill = lerpf(0.82, 0.05, clampf((t - 0.5) / 0.8, 0.0, 1.0)))


## Steps the scene at a fixed rate (the liquid reads the real frame time, so this is just the
## pose schedule) and saves a frame per step.
func _frames(name: String, count: int, pose: Callable) -> void:
	var start: int = _count.get(name, 0)
	for i in count:
		pose.call(i / FPS)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%03d.png" % [out_dir, name, start + i])
	_count[name] = start + count

var _count := {}


static func _load_jar(path: String) -> Mesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("can't load " + path)
		return null
	var scene: Node = doc.generate_scene(state)
	var nodes: Array = [scene]
	nodes.append_array(scene.find_children("*", "", true, false))
	for n in nodes:
		if n is MeshInstance3D and n.mesh != null:
			return n.mesh
		if n is ImporterMeshInstance3D and n.mesh != null:
			return n.mesh.get_mesh()
	return null
