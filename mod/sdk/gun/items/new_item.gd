## An item the game doesn't have. This is what they all need: an entry in the game's item list, a scene to
## stand on the table, and something for each player to hold. installer.gd makes one per spec at every match
## and calls install_resources once, then install_player for each player instance.
##
## Everything starts as a copy of the beer, so the beer's hand poses and places on the table fit.
##
## A spec: {id, key, name (as the game shows it), description (the tooltip), per_player (how many one player
## can hold), on_table (how many there can be in all), maker (the script that extends this)}.
extends RefCounted

const Wav = preload("../../fx/wav.gd")

const BEER := 5
const CIGARETTES := 4                                 # what's held in the hands for smaller things
const PINCH := "hand parent_R_grabbing generic_pinch" # the game's, for a single cigarette
const FP_ANIM := "use item id %d first person"
const TP_ANIM := "use item id %d third person"

var spec: Dictionary
var key: String
var id: int
var failed := ""
var log_line: Callable
var liquid: ShaderMaterial # a shader it brings along, to be compiled before it's seen (null: none)

var _assets := ""


func _init(item_spec: Dictionary, mod_dir: String, args: Dictionary, logger: Callable) -> void:
	spec = item_spec
	key = spec.key
	id = int(spec.id)
	log_line = logger
	_assets = mod_dir.path_join("assets")
	_setup(args)


# --- What each kind fills in ------------------------------------------------------------------------------------

## Load what it needs. If that goes wrong, say so in `failed`.
func _setup(_args: Dictionary) -> void:
	pass


## Something of its own that has to be in the scene all match, or null.
func node() -> Node:
	return null


## The beer's mesh is known now: line ours up with it.
func _fit(_beer: Mesh) -> void:
	pass


## `body` is the beer on the table: make it ours. `root` has to own anything added.
func _dress(_body: MeshInstance3D, _root: Node3D) -> void:
	pass


## The entry's sounds. They're the beer's until this changes them. `others`: the game's item list.
func _set_sounds(_entry, _others: Array) -> void:
	pass


## The hand others take it with, "L" or "R".
func _side() -> String:
	return "L"


## Does it have to know more before it's done? Then the game leaves it at that, and it calls EndItemInteraction itself.
func _asks() -> bool:
	return false


## Props and animations on one player instance. `fp_player`/`tp_player` are its item animators.
func _equip(_p, _fp_player: AnimationPlayer, _tp_player: AnimationPlayer) -> void:
	pass


# --- Once per match -----------------------------------------------------------------------------------------------

## Its entry in the game's item list: a copy of the beer's with its own id, or the game's own slot if it has
## one it doesn't use.
func install_resources(gs) -> bool:
	var beer = null
	var slot = null
	for r in gs.MAIN_item_resource_array:
		if r.id == BEER:
			beer = r
		elif r.id == id:
			slot = r
	if beer == null:
		failed = "the game has no item 5 (beer)"
		return false
	if slot == null:
		slot = beer.duplicate()
		slot.id = id
		gs.MAIN_item_resource_array.append(slot)
	var beer_node: Node = beer.instance.instantiate()
	var beer_mesh = beer_node.get_child(3)
	if not beer_mesh is MeshInstance3D:
		beer_node.free()
		failed = "the beer scene changed shape (game update?)"
		return false
	_fit(beer_mesh.mesh)
	beer_node.free()

	var scene := _table_scene(beer.instance)
	if scene == null:
		failed = "couldn't build the table scene"
		return false
	slot.instance = scene
	slot.name = key
	for prop in [
		"sound_pick_up_fp", "sound_place_down_fp", "sound_pick_up_tp", "sound_place_down_tp",
		"sound_initial_interaction_fp", "sound_initial_interaction_tp",
		"pos_in_briefcase_local", "rot_in_briefcase_local", "pos_out_briefcase_local",
		"rot_out_briefcase_local", "pos_Y_offset_from_carriage",
	]:
		slot.set(prop, beer.get(prop))
	_set_sounds(slot, gs.MAIN_item_resource_array)
	slot.pos_grid_offset_array_local = beer.pos_grid_offset_array_local.duplicate()
	slot.rot_grid_offset_array_local = beer.rot_grid_offset_array_local.duplicate()
	slot.max_amount_on_table = int(spec.per_player)
	slot.max_amount_on_table_global = int(spec.on_table)
	slot.distribution_enabled = false # whoever brings it turns it on (host only)
	return true


## The beer's table scene with our model in it and the item renamed and renumbered.
func _table_scene(beer_scene: PackedScene) -> PackedScene:
	var root: Node3D = beer_scene.instantiate()
	root.scene_file_path = ""
	root.name = "item parent_" + key
	var indicator = root.get_child(0)
	indicator.itemName = spec.name
	indicator.itemDescription = spec.description
	var branch = root.get_child(1)
	branch.item_id = id
	branch.itemName = key
	branch.which_hand_to_grab_with = _side()
	branch.has_secondary_interaction = _asks()
	_dress(root.get_child(3), root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	return packed if err == OK else null


# --- Once per player ------------------------------------------------------------------------------------------------

func install_player(p, fp_player: AnimationPlayer, tp_player: AnimationPlayer, slots: int) -> void:
	for array in ["user_item_array_offset_y", "user_item_array_hand_R", "user_item_array_mesh_R", "user_item_array_hand_L", "user_item_array_mesh_L"]:
		var a: Array = p.get(array)
		while a.size() < slots: # never an empty slot: the game walks these arrays
			a.append(a[BEER])
	p.user_item_array_offset_y[id] = p.user_item_array_offset_y[BEER]
	_equip(p, fp_player, tp_player)


## What each hand holds when it holds one of these, in the beer's hand pose: {side: the mesh node}. That hand also
## holds the beer's mesh, which the game shows for a beer and never hides again (only the hand), so it's kept hidden.
func _put_in_hands(p, mesh: Mesh) -> Dictionary:
	var out := {}
	for side in ["R", "L"]:
		var hands: Array = p.get("user_item_array_hand_" + side)
		var meshes: Array = p.get("user_item_array_mesh_" + side)
		var prop := _clone(meshes[BEER], "mesh_" + key, mesh)
		hands[id] = hands[BEER]
		meshes[id] = prop
		meshes[BEER].visible = false
		prop.visibility_changed.connect(_hide_beer.bind(prop, meshes[BEER]))
		out[side] = prop
	return out


## The same, in the hands for smaller things, at `places` ({side: Transform3D, in the hand's own space}). `pinched`: between
## finger and thumb, in the right hand.
func _put_between_fingers(p, mesh: Mesh, places: Dictionary, pinched: bool) -> void:
	for side in places:
		var hands: Array = p.get("user_item_array_hand_" + side)
		var meshes: Array = p.get("user_item_array_mesh_" + side)
		var hand: Node3D = hands[CIGARETTES]
		var pinch: Node3D = hand.get_parent().get_node_or_null(PINCH) if pinched and side == "R" else null
		var prop := _clone(meshes[CIGARETTES], "mesh_" + key, mesh)
		if pinch != null and prop.get_parent() != pinch:
			prop.get_parent().remove_child(prop)
			pinch.add_child(prop)
		prop.transform = places[side]
		hands[id] = pinch if pinch != null else hand
		meshes[id] = prop


static func _hide_beer(prop: Node3D, beer: Node3D) -> void:
	if prop.visible:
		beer.visible = false


# --- Helpers ----------------------------------------------------------------------------------------------------------

static func _wear(node: MeshInstance3D, mesh: Mesh) -> void:
	node.mesh = mesh
	node.material_override = null
	for i in node.get_surface_override_material_count():
		node.set_surface_override_material(i, null)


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

