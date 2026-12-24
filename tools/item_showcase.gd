## Item showcase: our items, guns, dice and cards in a window, outside the game, lit and graded like the
## game's camera (the same grading as tools/liquid_lab.gd), with the sloshing liquid live.
## Run with ./tools/showcase.ps1.
##
##   Left/Right or 1-5   pick an item or a gun (the camera moves to it, it turns slowly); 1-5 not from Liar's Deck
##   0 or Tab            all of them
##   Space               an item: drink it (open, lift, tip, drain, put back), with its sounds
##   S                   shake the table
##   Mouse drag / wheel  orbit / zoom
##   F12                 save a screenshot to .tools/showcase/
##   Esc                 quit
##
## The rest (GUNS) have keys of their own, listed at the bottom of the window.
## With `-- shots` it saves a set of stills to .tools/showcase/ and quits; `-- shots only=revolver`
## just those of one gun.
extends SceneTree

const Items = preload("res://mod/mutations/last_call/bar/items.gd")
const RevolverItems = preload("res://mod/modes/russian_roulette/items/catalog.gd")
const DrinkItem = preload("res://mod/mutations/last_call/bar/drink_item.gd")
const Liquid = preload("res://mod/sdk/fx/liquid.gd")
const Wav = preload("res://mod/sdk/fx/wav.gd")
const Exhibit = preload("showcase_exhibit.gd")
const Act = preload("showcase_act.gd")

## What isn't a drink: id -> its script. An exhibit (showcase_exhibit.gd) has keys of its own; an item with moves
## (mod/sdk/fx/act.gd) also says where it stands. Loaded one by one, so one that's broken only leaves itself out.
const GUNS := {
	"double_barrel": {"script": "res://tools/showcase_gun.gd"},
	"revolver": {"script": "res://tools/showcase_revolver.gd"},
	"gun_oil": {"script": "res://mod/modes/russian_roulette/items/gun_oil.gd", "at": Vector3(-3.9, 0, 2.6)},
	"loose_round": {"script": "res://mod/modes/russian_roulette/items/loose_round.gd", "at": Vector3(-1.3, 0, 2.6)},
	"bad_penny": {"script": "res://mod/modes/russian_roulette/items/bad_penny.gd", "at": Vector3(1.3, 0, 2.6)},
	"dentists_mirror": {"script": "res://mod/modes/russian_roulette/items/dentists_mirror.gd", "at": Vector3(3.9, 0, 2.6)},
	"toe_tag": {"script": "res://mod/modes/russian_roulette/items/toe_tag.gd", "at": Vector3(6.5, 0, 2.6)},
	"liars_dice": {"script": "res://tools/showcase_dice.gd"},
	"liars_deck": {"script": "res://tools/showcase_deck.gd"},
	"peephole": {"script": "res://tools/showcase_dice_item.gd"},
	"rabbits_foot": {"script": "res://tools/showcase_dice_item.gd"},
	"pliers": {"script": "res://tools/showcase_dice_item.gd"},
}

## The game renders at 960x540; the window scales that up without smoothing.
const GAME_RES := Vector2i(960, 540)
const SPACING := 2.6
const TABLE_TOP := 0.0

var world: Node3D
var cam: Camera3D
var title: Label
var desc: Label
var hint: Label
var out_dir := ""

var stands: Array[Node3D] = []   # one per item: turns and lifts
var drinks: Array[Node3D] = []   # what Space lifts (the whole item, or one glass)
var liquids: Array = []          # the liquid node in each drink (or null)
var lids: Array = []             # the lid on each (or null)
var speaker: AudioStreamPlayer
var keys: Array = []
var selected := -1               # -1: overview; after the items come the guns

var guns: Array = []             # showcase_exhibit.gd: they turn; the muzzle points left
var gun                          # the one being looked at, or null
var has_game_sounds := false

var yaw := 0.0
var pitch := 0.32
var dist := 7.5
var focus := Vector3.ZERO
var _cam_focus := Vector3.ZERO
var _cam_dist := 7.5
var _dragging := false
var _busy := false


func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://.tools/showcase")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = GAME_RES
	root.title = "Blackout Roulette: items"
	root.window_input.connect(_input_event)
	_build.call_deferred()


func _build() -> void:
	world = Node3D.new()
	root.add_child(world)
	speaker = AudioStreamPlayer.new()
	root.add_child(speaker)
	_environment()
	_table()
	var mod_dir := ProjectSettings.globalize_path("res://mod")
	keys = Items.ORDER.duplicate()
	var specs := Items.specs(DrinkItem)
	for i in keys.size():
		var item := DrinkItem.new(specs[i], mod_dir, {}, func(_s): pass)
		if item.failed != "":
			push_error("%s: %s" % [keys[i], item.failed])
			continue
		_place(item, (i - (keys.size() - 1) / 2.0) * SPACING)
	has_game_sounds = _load_game()
	for id in GUNS:
		if _only() in ["", id]:
			_place_gun(id, mod_dir)
	_ui()
	_select(-1)
	_cam_focus = focus
	_cam_dist = dist
	if "shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()


func _environment() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.035, 0.035)
	env.environment.ambient_light_energy = 0.0
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.tonemap_white = 1.0
	env.environment.adjustment_enabled = true
	env.environment.adjustment_brightness = 1.49
	env.environment.adjustment_contrast = 0.85
	env.environment.adjustment_saturation = 0.3
	world.add_child(env)
	# The game's room: a broad warm light over the table, a softer one from the player's side
	# and a dim cold one behind. No ambient light, like the game.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 5.0, 1.0)
	lamp.omni_range = 16.0
	lamp.omni_attenuation = 0.5
	lamp.light_energy = 2.2
	lamp.light_color = Color(1.0, 0.86, 0.7)
	lamp.shadow_enabled = true
	world.add_child(lamp)
	var key := OmniLight3D.new()
	key.position = Vector3(2.0, 2.4, 5.0)
	key.omni_range = 14.0
	key.light_energy = 0.55
	key.light_color = Color(1.0, 0.88, 0.8)
	world.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-3.0, 1.8, -3.0)
	rim.omni_range = 9.0
	rim.light_energy = 0.5
	rim.light_color = Color(0.8, 0.85, 1.0)
	world.add_child(rim)
	# The game posterizes to 8 levels per channel after grading.
	var post := CanvasLayer.new()
	post.layer = 1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)


## Olive, scuffed and ruled with pale lines, roughly the game's table.
func _table() -> void:
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24, 0.3, 16)
	top.mesh = box
	top.position = Vector3(0, TABLE_TOP - 0.15, 0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _table_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_scale = Vector3(6, 4, 1)
	m.roughness = 0.9
	top.material_override = m
	world.add_child(top)


static func _table_texture() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var base := Color(0.36, 0.34, 0.23)
	var stain := Color(0.28, 0.2, 0.17)
	for y in n:
		for x in n:
			var v := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var c := base.lerp(stain, clampf(v - 0.45, 0.0, 0.4))
			c = c.darkened(randf() * 0.03)
			if x % 64 == 0 or y % 64 == 0:
				c = Color(0.62, 0.58, 0.46)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The item standing on the table at x, built the way drink_item.gd builds its table scene.
func _place(item, x: float) -> void:
	var stand := Node3D.new()
	stand.position = Vector3(x, TABLE_TOP, 0)
	world.add_child(stand)
	var body := MeshInstance3D.new()
	body.mesh = item._table
	var lid: MeshInstance3D = null
	var lid_surface: int = DrinkItem._surface_named(item._table, "lid")
	if lid_surface >= 0: # on its own, so it can come off
		var rest: Array = range(item._table.get_surface_count()).filter(func(i): return i != lid_surface)
		body.mesh = DrinkItem._shifted(item._table, 0.0, rest)
		lid = MeshInstance3D.new()
		lid.mesh = DrinkItem._shifted(item._table, 0.0, [lid_surface])
		body.add_child(lid)
	lids.append(lid)
	body.position.y = -item._table.get_aabb().position.y
	stand.add_child(body)
	var drink: Node3D = stand
	var liquid = _pour(body, item.liquid, item._full())
	for i in item._spots.size():
		var piece := MeshInstance3D.new()
		piece.mesh = item._spot_mesh
		piece.position = item._spots[i] + Vector3(0, -item._spot_mesh.get_aabb().position.y, 0)
		body.add_child(piece)
		var l = _pour(piece, item.liquid, item._full())
		if i == 0: # Space lifts the first glass off the tray
			drink = piece
			liquid = l
	stands.append(stand)
	drinks.append(drink)
	liquids.append(liquid)


## The guns' sounds are the game's own: read from the installed game while this runs, never copied.
func _load_game() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("game="):
			return ProjectSettings.load_resource_pack(arg.trim_prefix("game="), false)
	return false


func _place_gun(id: String, folder: String) -> void:
	var spec: Dictionary = GUNS[id]
	var script = load(spec.script) if ResourceLoader.exists(spec.script) else null
	if script == null or not script.can_instantiate():
		push_error("%s is missing or doesn't compile" % spec.script)
		return
	var g = script.new()
	if not g is Exhibit:
		var act = g
		g = Act.new()
		g.act = act
		g.at = spec.at
		for item in RevolverItems.CATALOG.filter(func(i): return i.key == id):
			g.label = item.name
			g.about = item.description
	g.name = id
	world.add_child(g)
	if not g.build(folder):
		push_error("couldn't load the %s" % id)
		g.queue_free()
		return
	g.position = g.place()
	g.rotation.y = g.facing()
	g.changed.connect(_show_gun_status)
	guns.append(g)


func _show_gun_status() -> void:
	if gun != null:
		desc.text = gun.status() + ("" if has_game_sounds else "\n(silent: Buckshot Roulette isn't installed here)")


func _count() -> int:
	return stands.size() + guns.size()


func _pour(container: MeshInstance3D, template: ShaderMaterial, fill: float):
	if template == null:
		return null
	var l = Liquid.new()
	l.pour_into(container, template, fill)
	return l


func _ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	root.add_child(layer)
	title = _label(layer, 26, Vector2(0, 22))
	desc = _label(layer, 15, Vector2(0, 58))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # there's a lot of it by now
	hint = _label(layer, 12, Vector2(0, GAME_RES.y - 30))
	hint.modulate = Color(1, 1, 1, 0.55)


func _label(parent: Node, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(GAME_RES.x, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(l)
	return l


func _select(i: int) -> void:
	selected = i
	gun = guns[i - stands.size()] if i >= stands.size() else null
	hint.text = "LEFT/RIGHT PICK   %s   DRAG ORBIT   F12 SCREENSHOT   ESC QUIT" % (gun.hint() if gun != null else "SPACE DRINK   S SHAKE")
	for g in guns: # together only in the overview: up close they're in each other's way
		g.visible = i < 0 or g == gun
		if g != gun:
			g.rotation.y = g.facing()
		g.position = g.stage() if g == gun else g.place()
	for s in stands:
		s.visible = gun == null
	if i < 0:
		focus = Vector3(0, 1.4, -0.8)
		dist = 13.6
		title.text = "BLACKOUT ROULETTE"
		desc.text = "  ·  ".join(keys.map(func(k): return Items.name_of(k))) + "\n" + "  ·  ".join(guns.map(func(g): return g.title()))
	elif gun != null:
		focus = gun.position + gun.middle()
		dist = gun.distance()
		title.text = gun.title()
		_show_gun_status()
		gun.picked()
	else:
		focus = stands[i].position + Vector3(0, 1.1, 0)
		dist = 4.8
		title.text = Items.name_of(keys[i])
		desc.text = String(Items.CATALOG[keys[i]].description)
		_play(i, "place_down")


func _play(i: int, sound: String) -> void:
	_play_file("%s_%s" % [String(DrinkItem.SPECS[keys[i]].model).get_basename(), sound])


func _play_file(file: String) -> void:
	speaker.stream = Wav.load_file(ProjectSettings.globalize_path("res://mod/assets/%s.wav" % file))
	speaker.play()


func _process_frame(delta: float) -> void:
	for i in stands.size():
		if i == selected and not _busy:
			stands[i].rotation.y += delta * 0.5
	if gun != null and not gun.busy and gun.turns():
		gun.rotation.y += delta * 0.4
	var k := 1.0 - exp(-delta * 4.0)
	_cam_focus = _cam_focus.lerp(focus, k)
	_cam_dist = lerpf(_cam_dist, dist, k)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * _cam_dist
	cam.position = _cam_focus + offset
	cam.look_at(_cam_focus)


func _process(delta: float) -> bool:
	if cam != null:
		_process_frame(delta)
	return false


func _input_event(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			dist = maxf(dist * 0.9, 1.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			dist = minf(dist * 1.1, 20.0)
	elif event is InputEventMouseMotion and _dragging:
		yaw -= event.relative.x * 0.008
		pitch = clampf(pitch + event.relative.y * 0.006, -0.1, 1.3)
	elif event is InputEventKey and event.pressed and not event.echo:
		if gun != null and not gun.busy:
			gun.press(event.keycode)
		if gun != null and gun.takes(event.keycode):
			return
		match event.keycode:
			KEY_SPACE:
				if gun == null and selected >= 0 and not _busy:
					_drink(selected)
			KEY_ESCAPE:
				quit()
			KEY_LEFT:
				_select(wrapi(selected - 1, -1, _count()))
			KEY_RIGHT:
				_select(wrapi(selected + 1, -1, _count()))
			KEY_TAB, KEY_0:
				_select(-1)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_select(mini(event.keycode - KEY_1, _count() - 1))
			KEY_S:
				if gun == null and not _busy:
					_shake()
			KEY_F12:
				save_still("screenshot_%d" % Time.get_ticks_msec())


## Open it, tip it to the lips while it drains, put it back, top it up: the first-person timing,
## so it lines up with the sound (which ends with the empty hitting the floor; here, the table).
func _drink(i: int) -> void:
	_busy = true
	_play(i, "use_fp")
	var d := drinks[i]
	var l = liquids[i]
	var lid: MeshInstance3D = lids[i]
	var home := d.transform
	if lid != null:
		var t: Array = DrinkItem.FP_LID
		var spin := create_tween()
		spin.tween_interval(t[0])
		spin.tween_property(lid, "rotation:y", 5.2, t[1] - t[0])
		spin.parallel().tween_property(lid, "position:y", 0.14, t[1] - t[0])
		spin.tween_property(lid, "position", Vector3(1.3, 0.6, 0.8), t[2] - t[1])
		spin.parallel().tween_property(lid, "rotation", Vector3(1.8, 7.6, 1.5), t[2] - t[1])
		spin.tween_callback(lid.hide)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(d, "position", home.origin + Vector3(0, 1.4, 0), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(d, "rotation:z", 1.9, 0.25).set_trans(Tween.TRANS_SINE)
	if l != null:
		tw.tween_property(l, "fill", DrinkItem.DREGS, 0.5)
	else:
		tw.tween_interval(0.5)
	tw.tween_interval(0.1)
	tw.tween_property(d, "rotation:z", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(d, "position", home.origin, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.9)
	if l != null:
		tw.tween_property(l, "fill", 0.8, 0.9)
	await tw.finished
	if lid != null:
		lid.transform = Transform3D()
		lid.show()
	_busy = false


func _shake() -> void:
	_busy = true
	var tw := create_tween()
	for s in stands:
		tw.parallel().tween_method(func(t: float): s.position.x = s.get_meta("x", s.position.x) + 0.35 * sin(t * TAU * 3.0) * (1.0 - t), 0.0, 1.0, 1.0)
		s.set_meta("x", s.position.x)
	await tw.finished
	_busy = false


func save_still(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [out_dir, name]
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


static func _only() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			return arg.trim_prefix("only=")
	return ""


## Stills for a quick look without opening the window yourself.
func _shots() -> void:
	var only := _only()
	await wait(1.0)
	if only == "":
		await _item_stills()
	for g in guns:
		if only in ["", String(g.name)]:
			_select(stands.size() + guns.find(g))
			await g.stills(self)
	quit()


func _item_stills() -> void:
	await save_still("overview")
	for i in stands.size():
		_select(i)
		await wait(2.2)
		await save_still(keys[i])
	_select(0)
	await wait(2.0)
	_drink(0)
	await wait(0.42)
	await save_still("moonshine_opening")
	await wait(0.7)
	await save_still("moonshine_drinking")
	await wait(3.0)
	_select(2)
	await wait(2.0)
	_drink(2)
	await wait(1.1)
	await save_still("round_on_the_house_drinking")
	await wait(2.0)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
