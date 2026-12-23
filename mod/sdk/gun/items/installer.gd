## Puts the new items into the match on this machine: everything any gamemode or mutation brings (their
## new_items()), whatever is being played. The game looks items up by id in several lists, so there can't be a gap: it's all of
## them or none. Waits for the player instances, installs, and goes idle.
##
## Installing only makes an item possible: whoever brings it deals it out (host only). Once a match, even if
## the gamemode changes before it starts.
extends Node

signal finished

const NAME := "item installer"
const GAME_ITEMS := 10 # the game's own ids go up to here

const FP_PLAYER := "user managers/animations_first person/animator_items"
const TP_PLAYER := "user managers/animations_third person/animator_items third person"

var session # sdk/session.gd
var items: Array = [] # new_item.gd, by id

var _done := false
var _slots := 0
var _resources_done := false
var _players_done := {}


## The one at work in this match.
static func of(for_session: Node) -> Node:
	var it := for_session.get_node_or_null(NAME)
	if it == null:
		it = new()
		it.name = NAME
		it.session = for_session
		for_session.add_child(it)
	return it


## Every new item there is, by id. `makers`: the scripts of the gamemodes and mutations.
static func specs(makers: Array) -> Array:
	var out := []
	for script in makers:
		out.append_array(script.new_items())
	out.sort_custom(func(a, b): return a.id < b.id)
	return out


## How long the game's lists by item id have to be.
static func slots(makers: Array) -> int:
	return 1 + specs(makers).reduce(func(most, spec): return maxi(most, int(spec.id)), GAME_ITEMS)


## The keys of the items, once every player has them. None if any of them failed.
func installed() -> Array:
	if not _done:
		await finished
	return items.map(func(i): return i.key)


func _ready() -> void:
	_slots = slots(session.makers())
	for spec in specs(session.makers()):
		var item = spec.maker.new(spec, session.base_dir, session.args, session.log_line)
		items.append(item)
		if item.failed != "":
			_give_up(item)
			return
		if item.node() != null:
			add_child(item.node())


func _give_up(item) -> void:
	session.log_line("%s FAILED: %s. No new items this match; reinstall the mod if this keeps happening." % [item.spec.name, item.failed])
	items.clear()


func _process(_delta: float) -> void:
	var table = session.table
	if not table.in_match():
		return
	var gs = table.game_state()
	if gs == null:
		return
	if not _resources_done:
		_resources_done = true
		for item in items.duplicate():
			if not item.install_resources(gs):
				_give_up(item)
				break
	var all: Array = table.all_props()
	for p in all:
		if p == null or _players_done.has(p.get_instance_id()) or not p.is_node_ready():
			continue
		var inst: Node = p.get_parent().get_parent()
		var fp_player: AnimationPlayer = inst.get_node_or_null(FP_PLAYER)
		var tp_player: AnimationPlayer = inst.get_node_or_null(TP_PLAYER)
		for item in items.duplicate():
			if fp_player == null or tp_player == null:
				item.failed = "the player scene changed shape (game update?)"
			else:
				item.install_player(p, fp_player, tp_player, _slots)
			if item.failed != "":
				_give_up(item)
				break
		_players_done[p.get_instance_id()] = true
	if not all.is_empty() and _players_done.size() == all.size():
		set_process(false)
		session.log_line("items installed for %d players: %s" % [all.size(), ", ".join(items.map(func(i): return i.key))])
		_warm_up_shader()
		_done = true
		finished.emit()


## Godot compiles a shader the first time it draws it, which stalls that frame (about 50 ms here).
## Draw a speck of it in front of the camera for a few frames now, before any shows up.
func _warm_up_shader() -> void:
	var cam := get_viewport().get_camera_3d()
	var template: ShaderMaterial = null
	for item in items:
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
