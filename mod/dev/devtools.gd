## Development only (--blackout-dump): writes what the mod needs to know about items, their
## scenes and their use animations to user://blackout_dump.txt, then quits.
extends Node

var mod
var table
var _out: PackedStringArray = []

const ANIM_FILTER := ["item id 2 ", "item id 4 ", "item id 5 ", "item id 7 "]
const DETAIL := ["use item id 4 first person", "use item id 4 third person", "use item id 5 first person", "use item id 5 third person"]


func _ready() -> void:
	await get_tree().create_timer(6.0).timeout
	var gs = table.game_state()
	_w("viewport: %s  window: %s  stretch: %s/%s" % [get_viewport().get_visible_rect().size, DisplayServer.window_get_size(),
		ProjectSettings.get_setting("display/window/stretch/mode"), ProjectSettings.get_setting("display/window/stretch/aspect")])
	_w("\n== item resources")
	for res in gs.MAIN_item_resource_array:
		_w("id %d %s dist=%s max=%d/%d scene=%s" % [res.id, res.name, res.distribution_enabled, res.max_amount_on_table,
			res.max_amount_on_table_global, res.instance.resource_path if res.instance else "null"])
		_w("   sounds fp pick=%s use=%s  offsets in=%s/%s out=%s/%s carriageY=%s" % [_p(res.sound_pick_up_fp), _p(res.sound_initial_interaction_fp),
			res.pos_in_briefcase_local, res.rot_in_briefcase_local, res.pos_out_briefcase_local, res.rot_out_briefcase_local, res.pos_Y_offset_from_carriage])
	var me = null
	for p in table.all_props():
		if p.is_active:
			me = p
	_w("\n== local player: %s  offset_y array=%s" % [me.user_name, me.user_item_array_offset_y])
	var inst: Node = me.get_parent().get_parent()
	_w("instance root: %s" % inst.get_path())
	for ap in _find(inst, "AnimationPlayer"):
		var names: Array = []
		for n in ap.get_animation_list():
			for f in ANIM_FILTER:
				if f in n:
					names.append(n)
		if names.is_empty():
			continue
		_w("\n-- AnimationPlayer %s (root_node=%s)" % [inst.get_path_to(ap), ap.root_node])
		for n in names:
			var a: Animation = ap.get_animation(n)
			_w("  %s  len=%.2f tracks=%d" % [n, a.length, a.get_track_count()])
			if n in DETAIL:
				for t in a.get_track_count():
					var line := "     [%d] type=%d path=%s keys=%d" % [t, a.track_get_type(t), a.track_get_path(t), a.track_get_key_count(t)]
					var ms: Array = []
					for k in a.track_get_key_count(t):
						if a.track_get_type(t) == Animation.TYPE_METHOD:
							ms.append("%.2f:%s" % [a.track_get_key_time(t, k), a.method_track_get_name(t, k)])
						elif "item id 5" in n:
							ms.append("%.2f=%s" % [a.track_get_key_time(t, k), a.track_get_key_value(t, k)])
					line += " " + " ".join(ms)
					_w(line)
	_w("\n== item scenes")
	for res in gs.MAIN_item_resource_array:
		if res.id in [2, 4, 5, 7] and res.instance:
			var node: Node = res.instance.instantiate()
			_w("-- id %d" % res.id)
			_tree(node, 1)
			node.free()
	_w("\n== hand arrays (size %d)" % me.user_item_array_mesh_R.size())
	for idx in [4, 5, 7]:
		for arr in ["user_item_array_hand_R", "user_item_array_mesh_R", "user_item_array_hand_L", "user_item_array_mesh_L"]:
			var n = me.get(arr)[idx] if idx < me.get(arr).size() else null
			_w("  %s[%d] = %s" % [arr, idx, inst.get_path_to(n) if n != null else "null"])
	_w("\n== mesh_R/L subtree for beer (5) and medicine (7)")
	for idx in [5, 7]:
		for arr in ["user_item_array_mesh_R", "user_item_array_mesh_L"]:
			var n = me.get(arr)[idx]
			if n != null:
				_tree(n, 1)
	_w("\n== third person detached meshes")
	var det = inst.find_child("user detatched meshes", true, false)
	if det:
		_tree(det, 1)
	_w("\n== first person items rig")
	var fp = inst.find_child("user first person view", true, false)
	if fp:
		var items = fp.get_node_or_null("items")
		if items:
			for c in items.get_children():
				if c.name.begins_with("beer") or c.name.begins_with("pill") or "medicine" in c.name:
					_tree(c, 1)
				else:
					_w("  %s <%s>" % [c.name, c.get_class()])
		for c in fp.get_children():
			if c.name.begins_with("light_mask"):
				_w("  light %s <%s>" % [c.name, c.get_class()])
	_w("\n== pickup indicators")
	for res in gs.MAIN_item_resource_array:
		var node: Node = res.instance.instantiate()
		var pi = node.get_child(0)
		_w("  id %d name=%s desc=%s hand=%s" % [res.id, pi.itemName, pi.itemDescription.replace("\n", " / "), node.get_child(1).which_hand_to_grab_with])
		node.free()
	_w("\n== interaction branch props (id 4)")
	for res in gs.MAIN_item_resource_array:
		if res.id == 4:
			var node: Node = res.instance.instantiate()
			var b = node.get_child(1)
			for prop in b.get_property_list():
				if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
					_w("  %s = %s" % [prop.name, str(b.get(prop.name)).left(120)])
			node.free()
	var f := FileAccess.open("user://blackout_dump.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out))
	f.close()
	mod.log_line("dump written to user://blackout_dump.txt")
	get_tree().quit()


func _tree(n: Node, depth: int) -> void:
	var s := "%s%s <%s>" % ["  ".repeat(depth), n.name, n.get_class()]
	if n.get_script():
		s += " script=" + n.get_script().resource_path.get_file()
	if n is Node3D:
		s += " pos=%s rot=%s scale=%s" % [n.position, n.rotation_degrees, n.scale]
	if n is MeshInstance3D and n.mesh:
		s += " mesh=%s aabb=%s" % [n.mesh.resource_path.get_file(), n.mesh.get_aabb().size]
		for i in n.mesh.get_surface_count():
			var m = n.get_active_material(i)
			if m is StandardMaterial3D:
				var tex = m.albedo_texture
				s += " | mat%d Standard tex=%s filter=%s shading=%s" % [i, "%s %s" % [tex.resource_path.get_file(), tex.get_size()] if tex else "none", m.texture_filter, m.shading_mode]
			elif m is ShaderMaterial:
				s += " | mat%d Shader %s" % [i, m.shader.resource_path.get_file() if m.shader else "?"]
			elif m:
				s += " | mat%d %s" % [i, m.get_class()]
	_w(s)
	for c in n.get_children():
		_tree(c, depth + 1)


func _find(root: Node, cls: String) -> Array:
	var out := []
	for c in root.get_children():
		if c.get_class() == cls:
			out.append(c)
		out.append_array(_find(c, cls))
	return out


static func _p(r) -> String:
	return r.resource_path.get_file() if r else "none"


func _w(s: String) -> void:
	_out.append(s)
