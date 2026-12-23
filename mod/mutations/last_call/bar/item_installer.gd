## Puts our drinks (items.gd) into the match on this machine: one drink_item.gd per item. Waits for the
## player instances, installs, and goes idle. Installing only makes an item *possible*: the host hands it
## out only when they're on (bar_adapter.gd). Once a match, even if the gamemode changes before it starts.
extends Node

signal finished

const NAME := "item installer"

const Items = preload("items.gd")
const DrinkItem = preload("drink_item.gd")
const GameItems = preload("../../../sdk/gun/game_items.gd")
const Wav = preload("../../../sdk/fx/wav.gd")

const FP_PLAYER := "user managers/animations_first person/animator_items"
const TP_PLAYER := "user managers/animations_third person/animator_items third person"

var session # sdk/session.gd
var pour_sounds := {} # item id -> AudioStreamWAV (null: silent)

var _done := false
var _keys: Array = []
var _items: Array = [] # DrinkItem, still installing or installed
var _resources_done := false
var _players_done := {}
var _beer_failed := false


## The one at work in this match.
static func of(for_session: Node) -> Node:
	var it := for_session.get_node_or_null(NAME)
	if it == null:
		it = new()
		it.name = NAME
		it.session = for_session
		for_session.add_child(it)
	return it


## The keys of the items that installed on every player, once they have.
func installed() -> Array:
	if not _done:
		await finished
	return _keys


func _ready() -> void:
	for key in Items.ORDER:
		var item := DrinkItem.new(key, session.base_dir, session.args, session.log_line)
		if item.failed != "": # the game indexes items by id: a gap would break the ones after it
			session.log_line("%s FAILED: %s. No new items this match; reinstall the mod." % [Items.name_of(key), item.failed])
			_items.clear()
			break
		_items.append(item)


func _drop(item) -> void:
	session.log_line("%s FAILED: %s. It stays out of the briefcase this match." % [Items.name_of(item.key), item.failed])
	_items.erase(item)


func _process(_delta: float) -> void:
	var table = session.table
	if not table.in_match():
		return
	var gs = table.game_state()
	if gs == null:
		return
	if not _resources_done:
		for item in _items.duplicate():
			if not item.install_resources(gs):
				_drop(item)
		_resources_done = true
	var all: Array = table.all_props()
	for p in all:
		if p == null or _players_done.has(p.get_instance_id()) or not p.is_node_ready():
			continue
		var inst: Node = p.get_parent().get_parent()
		var fp_player: AnimationPlayer = inst.get_node_or_null(FP_PLAYER)
		var tp_player: AnimationPlayer = inst.get_node_or_null(TP_PLAYER)
		for item in _items.duplicate():
			if fp_player == null or tp_player == null:
				item.failed = "the player scene changed shape (game update?)"
			else:
				item.install_player(p, fp_player, tp_player)
			if item.failed != "":
				_drop(item)
		var beer_failed := DrinkItem.install_beer_pour(p, fp_player, tp_player) if fp_player != null and tp_player != null else "no animators"
		if beer_failed != "" and not _beer_failed:
			_beer_failed = true
			session.log_line("beer pouring FAILED: %s" % beer_failed)
		_players_done[p.get_instance_id()] = true
	if not all.is_empty() and _players_done.size() == all.size():
		set_process(false)
		_keys = _items.map(func(i): return i.key) if _items.size() == Items.ORDER.size() and not _beer_failed else []
		session.log_line("items installed for %d players: %s" % [all.size(), ", ".join(_keys)])
		_load_pour_sounds()
		_warm_up_shader()
		_done = true
		finished.emit()


func _load_pour_sounds() -> void:
	var assets: String = session.path("assets")
	for id in Items.POURABLE:
		var name := "beer"
		if id != GameItems.BEER:
			name = String(DrinkItem.SPECS[Items.key_of(id)].model).get_basename()
		var stream := Wav.load_file(assets.path_join(name + "_pour.wav"))
		if stream == null:
			session.log_line("couldn't load %s_pour.wav: pouring it is silent" % name)
		pour_sounds[id] = stream


## Godot compiles a shader the first time it draws it, which stalls that frame (about 50 ms here).
## Draw a speck of liquid in front of the camera for a few frames now, before any shows up.
func _warm_up_shader() -> void:
	var cam := get_viewport().get_camera_3d()
	var template: ShaderMaterial = null
	for item in _items:
		if item.liquid != null:
			template = item.liquid
			break
	if cam == null or template == null:
		return
	if session.args.has("dump-env"): # testing: what the game's camera does to colours
		var env: Environment = cam.environment if cam.environment != null else get_viewport().find_world_3d().environment
		if env != null:
			var keys := ["background_mode", "background_color", "ambient_light_source", "ambient_light_color", "ambient_light_energy",
				"tonemap_mode", "tonemap_exposure", "tonemap_white", "glow_enabled", "glow_intensity", "glow_strength",
				"glow_bloom", "glow_blend_mode", "glow_hdr_threshold", "glow_hdr_scale", "adjustment_enabled",
				"adjustment_brightness", "adjustment_contrast", "adjustment_saturation", "fog_enabled", "ssao_enabled", "sdfgi_enabled"]
			session.log_line("env: " + ", ".join(keys.map(func(k): return "%s=%s" % [k, env.get(k)])))
		var attrs = cam.attributes
		session.log_line("camera attributes: %s; post nodes: %s" % [attrs, get_tree().root.find_children("*", "ColorRect", true, false).map(func(n): return "%s(%s)" % [n.name, n.material.shader.resource_path if n.material is ShaderMaterial and n.material.shader else "-"])])
	var speck := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.002
	speck.mesh = box
	speck.material_override = template
	speck.position = Vector3(0, 0, -0.5)
	cam.add_child(speck)
	for i in 4:
		await get_tree().process_frame
	speck.queue_free()
