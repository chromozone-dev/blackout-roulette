## Puts Moonshine into the match on this machine: the jar model (assets/moonshine.glb, built by
## tools/build-assets.ps1), its table scene, the props players hold and drink from, and its use
## animations. Everything is cloned from the beer, the closest thing the game has to a jar, and
## lands in item slot 7 (see core/moonshine.gd).
##
## Added under mp_main at every match. Waits for the player instances, installs, tells the mod,
## and goes idle. Installing only makes Moonshine *possible*: the host hands it out only when
## the mod says items are on (core/lobby.gd).
extends Node

const Moonshine = preload("../../core/moonshine.gd")
const Liquid = preload("../fx/liquid.gd")

const BEER := 5
const FP_PLAYER := "user managers/animations_first person/animator_items"
const TP_PLAYER := "user managers/animations_third person/animator_items third person"
const FP_BEER := "user first person view/items/beer can main"
const TP_BEER_DROPPED := "user third person view/user detatched meshes/mesh_beer"
## The beer's use animations drink, then rack the shotgun to eject a shell. Moonshine keeps the
## drink and stops here.
const FP_CUT := 2.2
const TP_CUT := 2.1
## Third person: when the beer animation drops the can (the hand prop must vanish with it).
const TP_DROP := 1.63
## How full the jar is (game/fx/liquid.gd), and when the drink drains it: first person while
## the jar is tipped back (beer keys 0.83-1.41), third person while it's at the mouth.
const FULL := 0.82 # the surface sits just above the label
const DREGS := 0.05
const FP_DRAIN := [0.9, 1.45]
const TP_DRAIN := [0.6, 1.1]
const LIQUID_BODY := Color(0.62, 0.26, 0.03) # deep amber: lighter read as milky white through the grading
const LIQUID_TOP := Color(0.78, 0.4, 0.08)
const FP_GLOW := 0.3
## --blackout-liquid-swatches deals these out across the jars (testing colours in-game).
const LIQUID_CANDIDATES := [
	[Color(0.85, 0.5, 0.12), Color(0.95, 0.68, 0.25)],
	[Color(0.62, 0.26, 0.03), Color(0.78, 0.4, 0.08)],
]
const FP_ANIM := "use item id %d first person"
const TP_ANIM := "use item id %d third person"

var mod
var table
var failed := ""

var _jar_table: Mesh   # bottom aligned with the beer's: stands on the table
var _jar_hand: Mesh    # centred: held like the can
var _jar_lips: Mesh    # first person, no lid: the glass rim meets the mouth like the can's
var _jar_lid: Mesh     # first person: the lid, unscrewed and tossed as the drink starts
var _liquid: ShaderMaterial
var _resources_done := false
var _players_done := {}


func _ready() -> void:
	var base: String = (mod.get_script() as Script).resource_path.get_base_dir()
	var jar := _load_mesh(base.path_join("assets/moonshine.glb"))
	if jar == null:
		_fail("couldn't load assets/moonshine.glb")


func _process(_delta: float) -> void:
	if failed != "" or not table.in_match():
		return
	var gs = table.game_state()
	if gs == null:
		return
	if not _resources_done:
		_resources_done = _install_resources(gs)
		if failed != "":
			return
	var all: Array = table.all_props()
	for p in all:
		if p == null or _players_done.has(p.get_instance_id()) or not p.is_node_ready():
			continue
		_install_player(p)
		if failed != "":
			return
		_players_done[p.get_instance_id()] = true
	if _resources_done and not all.is_empty() and _players_done.size() == all.size():
		set_process(false)
		mod.log_line("moonshine installed for %d players" % all.size())
		_warm_up_shader()
		mod.on_items_installed()


## Godot compiles a shader the first time it draws it, which stalls that frame (about 50 ms here).
## Draw a speck of liquid in front of the camera for a few frames now, before any jar shows up.
func _warm_up_shader() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _liquid == null:
		return
	if mod.args.has("dump-env"): # testing: what the game's camera does to colours
		var env: Environment = cam.environment if cam.environment != null else get_viewport().find_world_3d().environment
		if env != null:
			var keys := ["background_mode", "background_color", "ambient_light_source", "ambient_light_color", "ambient_light_energy",
				"tonemap_mode", "tonemap_exposure", "tonemap_white", "glow_enabled", "glow_intensity", "glow_strength",
				"glow_bloom", "glow_blend_mode", "glow_hdr_threshold", "glow_hdr_scale", "adjustment_enabled",
				"adjustment_brightness", "adjustment_contrast", "adjustment_saturation", "fog_enabled", "ssao_enabled", "sdfgi_enabled"]
			mod.log_line("env: " + ", ".join(keys.map(func(k): return "%s=%s" % [k, env.get(k)])))
		var attrs = cam.attributes
		mod.log_line("camera attributes: %s; post nodes: %s" % [attrs, get_tree().root.find_children("*", "ColorRect", true, false).map(func(n): return "%s(%s)" % [n.name, n.material.shader.resource_path if n.material is ShaderMaterial and n.material.shader else "-"])])
	var speck := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.002
	speck.mesh = box
	speck.material_override = _liquid
	speck.position = Vector3(0, 0, -0.5)
	cam.add_child(speck)
	for i in 4:
		await get_tree().process_frame
	speck.queue_free()


func _fail(why: String) -> void:
	failed = why
	set_process(false)
	mod.log_line("MOONSHINE FAILED: %s. No new items this match." % why)


# --- Model ------------------------------------------------------------------------------------

func _load_mesh(path: String) -> Mesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var root: Node = doc.generate_scene(state)
	if root == null:
		return null
	var mesh: Mesh = null
	var nodes: Array = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for n in nodes:
		if n is MeshInstance3D and n.mesh != null:
			mesh = n.mesh
			break
		if n is ImporterMeshInstance3D and n.mesh != null:
			mesh = n.mesh.get_mesh()
			break
	root.free()
	if mesh == null:
		return null
	for i in mesh.get_surface_count():
		var m = mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			# The game's item textures use nearest + mipmaps: crunchy up close, calm far away.
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_jar_table = mesh
	_jar_hand = mesh
	_jar_lips = mesh
	return mesh


## Copies of the jar lined up with the beer can's mesh (bottom, centre or top), so the jar can
## take the can's place in every scene and animation without moving any node.
func _align_to(beer: Mesh) -> void:
	var src: Mesh = _jar_table
	var b := beer.get_aabb()
	var j := src.get_aabb()
	_jar_table = _shifted(src, b.position.y - j.position.y)
	_jar_hand = _shifted(src, b.get_center().y - j.get_center().y)
	var lid := _surface_named(src, "lid")
	var body: Array = range(src.get_surface_count()).filter(func(i): return i != lid)
	var rim := _shifted(src, 0.0, body).get_aabb().end.y
	_jar_lips = _shifted(src, b.end.y - rim, body)
	_jar_lid = _shifted(src, b.end.y - rim, [lid]) if lid >= 0 else ArrayMesh.new()


static func _surface_named(mesh: Mesh, name: String) -> int:
	for i in mesh.get_surface_count():
		var m = mesh.surface_get_material(i)
		if m != null and m.resource_name == name:
			return i
	return -1


## A copy of `src` (only `surfaces`, if given) moved up by `dy`.
static func _shifted(src: Mesh, dy: float, surfaces: Array = []) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		if not surfaces.is_empty() and not i in surfaces:
			continue
		var arrays := src.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in v.size():
			v[k] = v[k] + Vector3(0, dy, 0)
		arrays[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(src.surface_get_primitive_type(i), arrays)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(i))
	return out


# --- Item resource (once per match) -----------------------------------------------------------

func _install_resources(gs) -> bool:
	var beer = null
	var slot = null
	for r in gs.MAIN_item_resource_array:
		if r.id == BEER:
			beer = r
		elif r.id == Moonshine.ID:
			slot = r
	if beer == null or slot == null:
		_fail("the game has no item %s" % ("5 (beer)" if beer == null else "7 slot"))
		return false
	var beer_node: Node = beer.instance.instantiate()
	var beer_mesh = beer_node.get_child(3)
	if not beer_mesh is MeshInstance3D:
		beer_node.free()
		_fail("the beer scene changed shape (game update?)")
		return false
	_align_to(beer_mesh.mesh)
	beer_node.free()
	_liquid = Liquid.material(LIQUID_BODY, LIQUID_TOP)
	_liquid.render_priority = -1 # under the glass
	if mod.args.has("no-liquid"): # testing: compare without the effect
		_liquid.shader = null
	if mod.args.has("liquid-swatches"): # testing: every jar a different candidate colour
		Liquid.test_palette = LIQUID_CANDIDATES

	var scene := _table_scene(beer.instance)
	if scene == null:
		_fail("couldn't build the table scene")
		return false
	slot.instance = scene
	slot.name = "moonshine"
	for prop in [
		"sound_pick_up_fp", "sound_place_down_fp", "sound_pick_up_tp", "sound_place_down_tp",
		"sound_initial_interaction_fp", "sound_initial_interaction_tp",
		"pos_in_briefcase_local", "rot_in_briefcase_local", "pos_out_briefcase_local",
		"rot_out_briefcase_local", "pos_Y_offset_from_carriage",
	]:
		slot.set(prop, beer.get(prop))
	slot.pos_grid_offset_array_local = beer.pos_grid_offset_array_local.duplicate()
	slot.rot_grid_offset_array_local = beer.rot_grid_offset_array_local.duplicate()
	slot.max_amount_on_table = 1
	slot.max_amount_on_table_global = 32
	slot.distribution_enabled = false # the mod turns it on (host only)
	return true


## The beer's table scene with the jar in it and the item renamed and renumbered.
func _table_scene(beer_scene: PackedScene) -> PackedScene:
	var root: Node3D = beer_scene.instantiate()
	root.scene_file_path = ""
	root.name = "item parent_moonshine"
	var indicator = root.get_child(0)
	indicator.itemName = Moonshine.NAME
	indicator.itemDescription = Moonshine.DESCRIPTION
	var branch = root.get_child(1)
	branch.item_id = Moonshine.ID
	branch.itemName = "moonshine"
	branch.which_hand_to_grab_with = "L"
	branch.has_secondary_interaction = false
	_wear(root.get_child(3), _jar_table)
	Liquid.new().pour_into(root.get_child(3), _liquid, FULL, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	return packed if err == OK else null


static func _wear(node: MeshInstance3D, mesh: Mesh) -> void:
	node.mesh = mesh
	node.material_override = null
	for i in node.get_surface_override_material_count():
		node.set_surface_override_material(i, null)


# --- Player instances --------------------------------------------------------------------------

func _install_player(p) -> void:
	var inst: Node = p.get_parent().get_parent()
	var fp_player: AnimationPlayer = inst.get_node_or_null(FP_PLAYER)
	var tp_player: AnimationPlayer = inst.get_node_or_null(TP_PLAYER)
	var fp_beer: Node3D = inst.get_node_or_null(FP_BEER)
	var tp_dropped: Node3D = inst.get_node_or_null(TP_BEER_DROPPED)
	if fp_player == null or tp_player == null or fp_beer == null or tp_dropped == null:
		_fail("the player scene changed shape (game update?)")
		return

	p.user_item_array_offset_y[Moonshine.ID] = p.user_item_array_offset_y[BEER]
	var held: Array[NodePath] = []
	var beer_in_hand: Array[NodePath] = []
	for side in ["R", "L"]:
		var hands: Array = p.get("user_item_array_hand_" + side)
		var meshes: Array = p.get("user_item_array_mesh_" + side)
		var jar := _clone(meshes[BEER], "mesh_moonshine", _jar_hand)
		Liquid.new().pour_into(jar, _liquid, FULL)
		hands[Moonshine.ID] = hands[BEER]
		meshes[Moonshine.ID] = jar
		# The jar borrows the beer's hand pose, and that hand also holds the beer's mesh. Keep
		# the beer hidden unless the game itself shows it (it does, for an actual beer).
		var tp_root = tp_player.get_node(tp_player.root_node)
		if _players_done.is_empty() and side == "L":
			var reset: Animation = tp_player.get_animation("RESET") if tp_player.has_animation("RESET") else null
			var in_reset := reset != null and reset.find_track(NodePath(String(tp_root.get_path_to(meshes[BEER])) + ":visible"), Animation.TYPE_VALUE) >= 0
			mod.log_line("moonshine: beer in hand was %s; RESET %s it" % ["visible" if meshes[BEER].visible else "hidden", "sets" if in_reset else "doesn't touch"])
		meshes[BEER].visible = false
		beer_in_hand.append(NodePath(String(tp_root.get_path_to(meshes[BEER])) + ":visible"))
		held.append(NodePath(String(tp_player.get_node(tp_player.root_node).get_path_to(jar)) + ":visible"))
	var fp_jar := _clone(fp_beer, "moonshine jar main", _jar_lips)
	if fp_jar.get_node_or_null("lid") == null:
		var lid := MeshInstance3D.new()
		lid.name = "lid"
		lid.mesh = _jar_lid
		lid.layers = fp_jar.layers
		fp_jar.add_child(lid)
	# First-person props only get the dim beer backlight: without more glow of its own the
	# amber goes black when you look down the jar mid-drink.
	var fp_liquid: ShaderMaterial = _liquid.duplicate()
	fp_liquid.set_shader_parameter("glow", FP_GLOW)
	Liquid.new().pour_into(fp_jar, fp_liquid, FULL)
	Liquid.new().pour_into(_clone(tp_dropped, "moonshine dropped", _jar_hand), _liquid, DREGS)

	# The animation library is shared by every player instance: the first install adds them.
	if not fp_player.has_animation(FP_ANIM % Moonshine.ID):
		var fp := _cut(fp_player.get_animation(FP_ANIM % BEER), FP_CUT, func(path: String) -> String:
			if "shotgun main parent" in path or "beer can main/" in path:
				return "" # the shotgun rack, the can's tab and lid
			return path.replace("items/beer can main:", "items/moonshine jar main:"))
		_unscrew_lid(fp, "../../" + FP_BEER.replace("beer can main", "moonshine jar main/lid"))
		_light_early(fp)
		_drain(fp, "../../" + FP_BEER.replace("beer can main", "moonshine jar main/liquid") + ":fill", FP_DRAIN)
		fp_player.get_animation_library("").add_animation(FP_ANIM % Moonshine.ID, fp)
	if not tp_player.has_animation(TP_ANIM % Moonshine.ID):
		var tp := _cut(tp_player.get_animation(TP_ANIM % BEER), TP_CUT, func(path: String) -> String:
			if "shotgun main parent" in path:
				return ""
			return path.replace("user detatched meshes/mesh_beer:", "user detatched meshes/moonshine dropped:"))
		for path in beer_in_hand:
			var t := tp.add_track(Animation.TYPE_VALUE)
			tp.track_set_path(t, path)
			tp.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
			tp.track_insert_key(t, 0.0, false)
		for path in held:
			var t := tp.add_track(Animation.TYPE_VALUE)
			tp.track_set_path(t, path)
			tp.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
			tp.track_insert_key(t, TP_DROP, false)
			_drain(tp, String(path).replace(":visible", "/liquid:fill"), TP_DRAIN)
		tp_player.get_animation_library("").add_animation(TP_ANIM % Moonshine.ID, tp)


## First person: the lid twists off and flies away while the jar comes up (the beer pops its
## tab at about the same time).
static func _unscrew_lid(a: Animation, lid: String) -> void:
	for spec in [
		[":position", [[0.0, Vector3.ZERO], [0.12, Vector3.ZERO], [0.42, Vector3(0.5, 1.1, 0.3)]]],
		[":rotation", [[0.0, Vector3.ZERO], [0.12, Vector3.ZERO], [0.42, Vector3(0.6, 4.0, 0.9)]]],
		[":visible", [[0.0, true], [0.42, false]]],
	]:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(lid + spec[0]))
		if spec[0] == ":visible":
			a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
		for key in spec[1]:
			a.track_insert_key(t, key[0], key[1])


## The jar empties while it's tipped back: full at the start of every use, dregs after.
static func _drain(a: Animation, path: String, window: Array) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath(path))
	a.track_insert_key(t, 0.0, FULL)
	a.track_insert_key(t, window[0], FULL)
	a.track_insert_key(t, window[1], DREGS)


## First-person props are lit only by this backlight, which the beer brings up at 0.57 s (after
## its tab pops). The lid comes off before that, so light the jar from the start.
static func _light_early(a: Animation) -> void:
	for t in a.get_track_count():
		if String(a.track_get_path(t)).ends_with("backlight_beer:light_energy"):
			for k in range(a.track_get_key_count(t) - 1, -1, -1):
				if a.track_get_key_time(t, k) < 1.0:
					a.track_remove_key(t, k)
			a.track_insert_key(t, 0.0, 0.0)
			a.track_insert_key(t, 0.12, 1.5)


## A hidden copy of `src` (same place, layers and shadows) wearing `mesh`, next to it.
static func _clone(src: Node3D, name: String, mesh: Mesh) -> MeshInstance3D:
	var existing = src.get_parent().get_node_or_null(NodePath(name))
	if existing != null:
		return existing
	var n := MeshInstance3D.new()
	n.name = name
	n.mesh = mesh
	n.transform = src.transform
	n.visible = false
	if src is GeometryInstance3D:
		n.layers = src.layers
		n.cast_shadow = src.cast_shadow
	src.get_parent().add_child(n)
	return n


## A copy of `src` with tracks renamed or dropped by `remap` (path -> new path, "" to drop),
## method tracks dropped, and everything after `cut` seconds removed.
static func _cut(src: Animation, cut: float, remap: Callable) -> Animation:
	var a: Animation = src.duplicate(true)
	for t in range(a.get_track_count() - 1, -1, -1):
		var path := ""
		if a.track_get_type(t) == Animation.TYPE_VALUE:
			path = remap.call(String(a.track_get_path(t)))
		if path == "":
			a.remove_track(t)
			continue
		a.track_set_path(t, NodePath(path))
		for k in range(a.track_get_key_count(t) - 1, -1, -1):
			if a.track_get_key_time(t, k) > cut + 0.001:
				a.track_remove_key(t, k)
	a.length = cut
	return a
