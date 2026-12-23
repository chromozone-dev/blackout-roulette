## One of our items, made drinkable: its model (mod/assets/<model>.glb, built by
## tools/build-assets.ps1), its table scene, the props players hold and drink from, and its use
## animations. Everything is cloned from the beer, the closest thing the game has to something
## you drink, so every item can reuse the beer's hand poses, table offsets and drinking moves.
##
## The model: the first mesh (or the one named `table`) stands on the table; the one named
## `hand` (or the same) is held and drunk from. A surface whose material is "liquid" sloshes
## (sdk/fx/liquid.gd); one called "lid" comes off as the drink starts. Empties named spot* stand a
## copy of the hand mesh on the table model at each (Round on the House's glasses on its tray).
extends "../../../sdk/gun/items/new_item.gd"

const Liquid = preload("../../../sdk/fx/liquid.gd")
const PourAnim = preload("pour_anim.gd")

## Settings key (items.gd) -> how it looks. liquid: [body, top] colours (dark and
## saturated: the game's grading washes colours out; see CLAUDE.md). fp_glow: first-person
## props are lit only by a dim backlight. full: how full the container is (0..1).
## pour, neck: the colour that runs out when it's poured away, and how wide the opening is.
## Its sounds are <model>_{pick_up,place_down,use_fp,use_tp}.wav, next to the model.
const SPECS := {
	"moonshine": {
		"model": "moonshine.glb",
		"liquid": [Color(0.62, 0.26, 0.03), Color(0.78, 0.4, 0.08)], # deep amber
		"fp_glow": 0.3, "full": 0.82, # the surface sits just above the label
		"pour": Color(0.62, 0.26, 0.03), "neck": 0.4,
	},
	"liquid_courage": {
		"model": "courage.glb", # a steel flask: no liquid to see
		"pour": Color(0.5, 0.2, 0.03), "neck": 0.12,
	},
	"round_on_the_house": {
		"model": "house.glb", "table": "tray", "hand": "glass",
		"liquid": [Color(0.5, 0.03, 0.02), Color(0.66, 0.08, 0.04)], # cinnamon schnapps red
		"fp_glow": 0.3, "full": 0.8,
		"pour": Color(0.5, 0.03, 0.02), "neck": 0.35,
	},
}
## --blackout-liquid-swatches deals these out across Moonshine's jars (testing colours in-game).
const LIQUID_CANDIDATES := [
	[Color(0.85, 0.5, 0.12), Color(0.95, 0.68, 0.25)],
	[Color(0.62, 0.26, 0.03), Color(0.78, 0.4, 0.08)],
]

const FP_BEER := "user first person view/items/beer can main"
const TP_BEER_DROPPED := "user third person view/user detatched meshes/mesh_beer"
## The beer's use animations drink, then rack the shotgun to eject a shell. Ours keep the
## drink and stop here.
const FP_CUT := 2.2
const TP_CUT := 2.1
## Third person: when the beer animation drops the can (the hand prop must vanish with it).
const TP_DROP := 1.63
## The last of the beer's hand and head keys to keep, and when they're back in place.
const HOME_FROM := 1.46
const HOME_AT := 1.95
## When the drink drains the container: first person while it's tipped back (beer keys
## 0.83-1.41), third person while it's at the mouth.
const DREGS := 0.05
const FP_DRAIN := [0.9, 1.45]
const TP_DRAIN := [0.6, 1.1]
## The lid turns until `off`, then flies clear by `gone`: [start, off, gone]. Third person is
## quicker, as the container is at the mouth by 0.65. assets/src/item_sounds.py uses the same times.
const FP_LID := [0.12, 0.38, 0.62]
const TP_LID := [0.03, 0.3, 0.58]

var look: Dictionary # its entry in SPECS
var _table: Mesh   # bottom aligned with the beer's: stands on the table
var _hand: Mesh    # centred, no lid: held like the can
var _hand_lid: Mesh # the lid that goes on it (null: no lid)
var _lips: Mesh    # first person, no lid: the rim meets the mouth like the can's
var _lid: Mesh     # the lid that goes on that one
var _spots: Array[Vector3] = [] # where copies of the hand mesh stand on the table mesh
var _spot_mesh: Mesh            # the hand mesh as modelled, for those copies
var _spot_dy := 0.0
var _fp_liquid: ShaderMaterial


func _setup(args: Dictionary) -> void:
	look = SPECS[key]
	if not _load_model(_assets.path_join(look.model)):
		failed = "couldn't load assets/%s" % look.model
		return
	if look.has("liquid"):
		liquid = Liquid.material(look.liquid[0], look.liquid[1])
		liquid.render_priority = -1 # under the glass
		if args.has("no-liquid"): # testing: compare without the effect
			liquid.shader = null
		_fp_liquid = liquid.duplicate()
		_fp_liquid.set_shader_parameter("glow", float(look.get("fp_glow", 0.04)))
		if key == "moonshine" and args.has("liquid-swatches"): # testing: every jar a different candidate colour
			Liquid.test_palette = LIQUID_CANDIDATES


func _full() -> float:
	return float(look.get("full", 0.8))


func _node_name(suffix: String) -> String:
	return "%s %s" % [key, suffix]


# --- Model ------------------------------------------------------------------------------------

func _load_model(path: String) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return false
	var root: Node = doc.generate_scene(state)
	if root == null:
		return false
	var meshes := {}
	var first: Mesh = null
	var nodes: Array = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for n in nodes:
		var mesh: Mesh = null
		if n is MeshInstance3D and n.mesh != null:
			mesh = n.mesh
		elif n is ImporterMeshInstance3D and n.mesh != null:
			mesh = n.mesh.get_mesh()
		elif String(n.name).begins_with("spot"):
			_spots.append((n as Node3D).position)
		if mesh != null:
			meshes[String(n.name)] = mesh
			if first == null:
				first = mesh
	root.free()
	_table = meshes.get(look.get("table", ""), first)
	_hand = meshes.get(look.get("hand", ""), _table)
	if _table == null or _hand == null:
		return false
	for mesh in [_table, _hand]:
		for i in mesh.get_surface_count():
			var m = mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				# The game's item textures use nearest + mipmaps: crunchy up close, calm far away.
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_spot_mesh = _hand
	_lips = _hand
	return true


## Copies of the model lined up with the beer can's mesh (bottom, centre or top), so they can
## take the can's place in every scene and animation without moving any node.
func _fit(beer: Mesh) -> void:
	var b := beer.get_aabb()
	var table_src: Mesh = _table
	_spot_dy = b.position.y - table_src.get_aabb().position.y
	_table = _shifted(table_src, _spot_dy)
	var src: Mesh = _hand
	var lid := _surface_named(src, "lid")
	var body: Array = range(src.get_surface_count()).filter(func(i): return i != lid)
	var to_centre := b.get_center().y - src.get_aabb().get_center().y
	_hand = _shifted(src, to_centre, body)
	_hand_lid = _shifted(src, to_centre, [lid]) if lid >= 0 else null
	var rim := _shifted(src, 0.0, body).get_aabb().end.y
	_lips = _shifted(src, b.end.y - rim, body)
	_lid = _shifted(src, b.end.y - rim, [lid]) if lid >= 0 else null


static func _surface_named(mesh: Mesh, name: String) -> int:
	for i in mesh.get_surface_count():
		var m = mesh.surface_get_material(i)
		if m != null and m.resource_name == name:
			return i
	return -1


func _pour(container: MeshInstance3D, template: ShaderMaterial, fill: float, owner_node: Node = null) -> void:
	if template != null:
		Liquid.new().pour_into(container, template, fill, owner_node)


# --- On the table -------------------------------------------------------------------------------

func _dress(body: MeshInstance3D, root: Node3D) -> void:
	_wear(body, _table)
	_pour(body, liquid, _full(), root)
	for i in _spots.size():
		var piece := MeshInstance3D.new()
		piece.name = "piece %d" % i
		piece.mesh = _spot_mesh
		piece.layers = body.layers
		piece.cast_shadow = body.cast_shadow
		# The spot is where the piece's bottom stands, in the table model's space.
		piece.position = _spots[i] + Vector3(0, _spot_dy - _spot_mesh.get_aabb().position.y, 0)
		body.add_child(piece)
		piece.owner = root
		_pour(piece, liquid, _full(), root)


func _set_sounds(entry, _others: Array) -> void:
	for sound in ["pick_up", "place_down", "use_fp", "use_tp"]:
		var file := _assets.path_join("%s_%s.wav" % [String(look.model).get_basename(), sound])
		var stream := Wav.load_file(file)
		if stream == null: # not worth losing the item over: it sounds like a beer
			log_line.call("%s: couldn't load %s, keeping the beer's sound" % [key, file.get_file()])
			continue
		match sound:
			"use_fp":
				entry.sound_initial_interaction_fp = stream
			"use_tp":
				entry.sound_initial_interaction_tp = stream
			_:
				entry.set("sound_%s_fp" % sound, stream)
				entry.set("sound_%s_tp" % sound, stream)


# --- Player instances --------------------------------------------------------------------------

func _equip(p, fp_player: AnimationPlayer, tp_player: AnimationPlayer) -> void:
	var inst: Node = p.get_parent().get_parent()
	var fp_beer: Node3D = inst.get_node_or_null(FP_BEER)
	var tp_dropped: Node3D = inst.get_node_or_null(TP_BEER_DROPPED)
	if fp_beer == null or tp_dropped == null:
		failed = "the player scene changed shape (game update?)"
		return
	var held: Array[NodePath] = []
	var beer_in_hand: Array[NodePath] = []
	var tp_root = tp_player.get_node(tp_player.root_node)
	var props := _put_in_hands(p, _hand)
	for side in props:
		var prop: MeshInstance3D = props[side]
		_put_lid(prop, _hand_lid)
		_pour(prop, liquid, _full())
		beer_in_hand.append(NodePath(String(tp_root.get_path_to(p.get("user_item_array_mesh_" + side)[BEER])) + ":visible"))
		held.append(NodePath(String(tp_root.get_path_to(prop)) + ":visible"))
	var fp_main := _node_name("main")
	var fp_prop := _clone(fp_beer, fp_main, _lips)
	_put_lid(fp_prop, _lid)
	_pour(fp_prop, _fp_liquid, _full())
	var dropped := _clone(tp_dropped, _node_name("dropped"), _hand)
	_pour(dropped, liquid, DREGS)

	# The animation library is shared by every player instance: the first install adds them.
	if not fp_player.has_animation(FP_ANIM % id):
		var fp := _cut(fp_player.get_animation(FP_ANIM % BEER), FP_CUT, func(path: String) -> String:
			if "shotgun main parent" in path or "beer can main/" in path:
				return "" # the shotgun rack, the can's tab and lid
			return path.replace("items/beer can main:", "items/%s:" % fp_main))
		if _lid != null:
			_unscrew_lid(fp, "../../" + FP_BEER.replace("beer can main", fp_main + "/lid"), FP_LID)
		_light_early(fp)
		if liquid != null:
			_drain(fp, "../../" + FP_BEER.replace("beer can main", fp_main + "/liquid") + ":fill", FP_DRAIN, _full())
		fp_player.get_animation_library("").add_animation(FP_ANIM % id, fp)
	if not tp_player.has_animation(TP_ANIM % id):
		var tp := _cut(tp_player.get_animation(TP_ANIM % BEER), TP_CUT, func(path: String) -> String:
			if "shotgun main parent" in path:
				return ""
			return path.replace("user detatched meshes/mesh_beer:", "user detatched meshes/%s:" % _node_name("dropped")))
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
			# The same prop is held again when the next one is taken from the briefcase, so once
			# it's out of sight, put the lid back and fill it up.
			if _hand_lid != null:
				_unscrew_lid(tp, String(path).replace(":visible", "/lid"), TP_LID, TP_DROP + 0.05, -1.0)
			if liquid != null:
				_drain(tp, String(path).replace(":visible", "/liquid:fill"), TP_DRAIN, _full(), TP_DROP + 0.05)
		_bring_hands_home(tp)
		tp_player.get_animation_library("").add_animation(TP_ANIM % id, tp)
	failed = PourAnim.install(inst, fp_player, tp_player, id, fp_prop, p.user_item_array_mesh_L[id],
		look.pour, look.neck, fp_player.get_animation(FP_ANIM % id), tp_player.get_animation(TP_ANIM % id))


## The game's own beer can be poured out too: the start and end of its animations, no shotgun.
static func install_beer_pour(p) -> String:
	var inst: Node = p.get_parent().get_parent()
	var fp_beer: Node3D = inst.get_node_or_null(FP_BEER)
	var fp_player: AnimationPlayer = p.item_interaction.animator_items_firstperson
	var tp_player: AnimationPlayer = p.item_interaction.animator_items_thirdperson
	if fp_beer == null:
		return "the player scene changed shape (game update?)"
	var no_shotgun := func(path: String) -> String: return "" if "shotgun main parent" in path else path
	var fp := _cut(fp_player.get_animation(FP_ANIM % BEER), FP_CUT, no_shotgun)
	_light_early(fp)
	var tp := _cut(tp_player.get_animation(TP_ANIM % BEER), TP_CUT, no_shotgun)
	_bring_hands_home(tp)
	return PourAnim.install(inst, fp_player, tp_player, BEER, fp_beer, p.user_item_array_mesh_L[BEER],
		Color(0.6, 0.36, 0.06), 0.25, fp, tp)


## Third person: from TP_DROP the beer sends both hands (one of them hidden) and the head off to
## rack the shotgun, and brings them back after our cut. Send them straight home instead.
static func _bring_hands_home(a: Animation) -> void:
	for t in a.get_track_count():
		var path := String(a.track_get_path(t))
		var hand: bool = path.contains("/main parent hand R:") or path.contains("/main parent hand L:")
		if not hand and not path.contains("/user model secondary parent:"):
			continue
		var home = a.track_get_key_value(t, 0)
		for k in range(a.track_get_key_count(t) - 1, 0, -1):
			if a.track_get_key_time(t, k) > HOME_FROM:
				a.track_remove_key(t, k)
		a.track_insert_key(t, HOME_AT, home)


## The lid of a prop, as its own mesh so it can come off. Its liquid and lid follow the prop's
## own visibility.
static func _put_lid(prop: MeshInstance3D, mesh: Mesh) -> void:
	if mesh == null or prop.get_node_or_null("lid") != null:
		return
	var lid := MeshInstance3D.new()
	lid.name = "lid"
	lid.mesh = mesh
	lid.layers = prop.layers
	lid.cast_shadow = prop.cast_shadow
	prop.add_child(lid)


## The lid is unscrewed, rising a little, then tossed aside while the container comes up. With
## `back_at`, it's on again from then. `side` is which way it goes: -1 for third person, or it
## flies through the drinker's face.
static func _unscrew_lid(a: Animation, lid: String, times: Array, back_at := -1.0, side := 1.0) -> void:
	var start: float = times[0]
	var off: float = times[1]
	var gone: float = times[2]
	var top := lerpf(off, gone, 0.45)
	var tracks := {
		":position": [[0.0, Vector3.ZERO], [start, Vector3.ZERO], [off, Vector3(0, 0.14, 0)], [top, Vector3(0.45 * side, 0.75, 0.3 * side)], [gone, Vector3(1.3 * side, 0.5, 0.8 * side)]],
		":rotation": [[0.0, Vector3.ZERO], [start, Vector3.ZERO], [off, Vector3(0, 5.2, 0)], [top, Vector3(0.7, 6.4, 0.6)], [gone, Vector3(1.8, 7.6, 1.5)]],
		":visible": [[0.0, true], [gone, false]],
	}
	for property in tracks:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(lid + property))
		if property == ":visible":
			a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
		var keys: Array = tracks[property]
		if back_at >= 0.0:
			keys.append([back_at - 0.01, keys[-1][1]])
			keys.append([back_at, keys[0][1]])
		for k in keys:
			a.track_insert_key(t, k[0], k[1])


## The container empties while it's tipped back: full at the start of every use, dregs after
## (full again from `back_at`, if given).
static func _drain(a: Animation, path: String, window: Array, full: float, back_at := -1.0) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath(path))
	a.track_insert_key(t, 0.0, full)
	a.track_insert_key(t, window[0], full)
	a.track_insert_key(t, window[1], DREGS)
	if back_at >= 0.0:
		a.track_insert_key(t, back_at - 0.01, DREGS)
		a.track_insert_key(t, back_at, full)


## First-person props are lit only by this backlight, which the beer brings up at 0.57 s (after
## its tab pops). The lid comes off before that, so light the prop from the start.
static func _light_early(a: Animation) -> void:
	for t in a.get_track_count():
		if String(a.track_get_path(t)).ends_with("backlight_beer:light_energy"):
			for k in range(a.track_get_key_count(t) - 1, -1, -1):
				if a.track_get_key_time(t, k) < 1.0:
					a.track_remove_key(t, k)
			a.track_insert_key(t, 0.0, 0.0)
			a.track_insert_key(t, 0.12, 1.5)