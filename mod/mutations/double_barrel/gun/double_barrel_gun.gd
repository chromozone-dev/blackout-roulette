## Double Barrel's shotgun: dresses the game's pump-action, on the table and in every player's
## hands, as a side-by-side (mod/assets/shotgun.glb, built by tools/build-assets.ps1).
##
## The game's nodes stay: only their meshes change, so everything the game does to its shotgun
## (hiding, fading, recoil, sawing) still works. The game's pump slides a node with the fore-end
## and the left hand on it. Ours carries the barrels, and in this player's copy of the animations
## every pump stroke becomes the barrels breaking open around HINGE and snapping shut.
##
## Sounds: the game's recordings have the pump's rack in them. They're hushed just for the moment
## the barrels move, and gun_sounds.gd plays instead.
##
## Added when the mutation turns on, once every mutation is ready (new items copy the beer's animations).
extends Node

const Barrels = preload("../buckshot/barrels.gd")
const GunSounds = preload("gun_sounds.gd")
const TableReload = preload("table_reload.gd")

const MODEL := "assets/shotgun.glb"
## Same as in assets/src/shotgun_model.py.
const CX := 0.055
const AXIS_X := 0.215
const AXIS_Z := 0.24
const BREECH := 0.42
const HINGE := Vector3(CX, 0.7, -0.2)

## Radians. With HINGE, enough for a shell to slide in and out over the receiver (its front edge is
## at RECEIVER_TOP) without touching it: see the test.
const OPEN_ANGLE := 0.87
const RECEIVER_TOP := 0.48
const SWING := 0.2           # seconds to open or close (the pump's 0.05 looks like a glitch here)
const STEPS := 6             # keys per swing: it's an arc
## The pump's place at rest, and the slide that counts as open (the magnifying glass only pulls
## it back a third of the way).
const PUMP_REST := 2.74078
const PUMP_OPEN := 0.37
const EJECT := 0.5           # how far an inspected shell slides out

## The rack in the game's recordings rings on a little after the pump stops.
const HUSH_AFTER := 0.1
const HUSH_FADE := 0.04
const SWING_DB := 4.0        # ours, up to the level of the rack they replace
## Both barrels at once kick harder than the game's shotgun: how far back, how far up and how long,
## times its own. In first person the game's already comes right up to the camera, so there it only climbs.
const BOTH_KICK := {"recoil first person": [1.0, 1.8, 1.3], "recoil third person": [1.35, 1.7, 1.3]}
const BOTH_SHAKE := [1.9, 1.7]  # strength and seconds, for whoever fires and whoever's hit
const WATCH_SHAKE := [0.3, 1.0] # for everyone else
const BOTH_THUMP := [-7.0, 0.55] # dB from the bang, pitch
const FP_FALLEN_TIPS := "user first person view/items/shotgun mesh_cut segment separate/shotgun mesh_cut segment"

const FRAME := "shotgun secondary parent/shotgun visible model parent"
const GUN := FRAME + "/shotgun kickback parent/shotgun parent"
const PUMP := "shotgun forestock empty parent"
const TIPS := "shotgun mesh_base/shotgun cut segment parent"
const WINDOW := "shotgun window empty parent"
const SHELL := WINDOW + "/single shell parent"
const SHELL_HALF := 0.5375   # the game's shell: its middle to its brass end

var session # sdk/session.gd
var table
var barrels: Barrels

var _parts := {}      # stock, barrels, tips, rim: Mesh
var _sounds := {}     # gun_sounds.gd's streams, or none
var _dressed := {}    # props instance id -> {rims, shell, players: [[AnimationPlayer, its own library]], ...}
var _undo: Array = [] # Callables that put the game's gun back
var _on_table := false
var _table_tips: MeshInstance3D
var _table_frame: Node3D
var _reload: TableReload
var failed := false


func _ready() -> void:
	_parts = load_parts(session.path(MODEL))
	if _parts.is_empty():
		_fail("couldn't load %s" % MODEL)
	_sounds = GunSounds.load_all(_assets())
	if _sounds.is_empty():
		session.log_line("couldn't load the gun's sounds: keeping the pump's")


func _assets() -> String:
	return session.path("assets")


func _fail(why: String) -> void:
	failed = true
	session.log_line("the double barrel's looks FAILED: %s. It plays the same with the game's shotgun." % why)
	_restore()


## Puts the game's shotgun back.
func remove() -> void:
	_restore()
	queue_free()


func _restore() -> void:
	_undo.reverse()
	for f in _undo:
		f.call()
	_undo.clear()
	_dressed.clear()
	if is_instance_valid(_reload):
		_reload.queue_free()
	_reload = null


func _process(delta: float) -> void:
	if failed or not table.in_match():
		return
	if not _on_table:
		_on_table = true
		_dress_table()
	for p in table.all_props():
		if p == null or not p.is_node_ready() or not session.prepared:
			continue
		if not _dressed.has(p.get_instance_id()):
			_dressed[p.get_instance_id()] = _dress_player(p)
			if failed:
				return
		var d: Dictionary = _dressed[p.get_instance_id()]
		for i in 2: # a shell being looked at brings its own brass
			d.rims[i].visible = barrels.loaded[i] and not (d.shell.visible and d.inspected == i)
		_hush(d, delta)
		_follow_fades(d)
		d.both_for = maxf(d.both_for - delta, 0.0)


## The magnifying glass is about to look into this barrel: that's where its shell slides out.
func aim(socket: int, barrel: int) -> void:
	var p = table.props(socket)
	if p == null or not _dressed.has(p.get_instance_id()):
		return
	var d: Dictionary = _dressed[p.get_instance_id()]
	d.inspected = barrel
	for entry in d.shell_tracks:
		var a: Animation = entry[0]
		for k in a.track_get_key_count(entry[1]):
			var v: Vector3 = a.track_get_key_value(entry[1], k)
			a.track_set_key_value(entry[1], k, Vector3(_barrel_x(barrel), v.y, v.z))


## From the shotgun hook, just before the bang: which barrel(s), and how many were live.
func fired(socket: int, barrel: int, lives: int) -> void:
	var p = table.props(socket)
	if p == null or failed or not _dressed.has(p.get_instance_id()):
		return
	var d: Dictionary = _dressed[p.get_instance_id()]
	var flash: Node3D = p.shotgun.muzzle_flash_plane
	var both := barrel == Barrels.BOTH
	session.dev.log_debug("fire", "%s, %d live" % [p.user_name, lives])
	flash.position.x = d.flash.origin.x + (0.0 if both else _barrel_x(barrel) - CX)
	flash.scale = d.flash.basis.get_scale() * (1.5 if lives >= 2 else 1.2 if both else 1.0)
	_set_kick(d, both)
	if both and lives > 0:
		_both_go_off(p)
	d.both_for = 4.0 if both else 0.0 # until the gun opens and both shells come out
	d.second_type = "live" if lives >= 2 else "blank"
	if lives >= 2:
		await get_tree().create_timer(0.17, false).timeout # the bang comes 0.1 s after this
		if is_instance_valid(p):
			var sounds: Array = p.shotgun.sounds_live
			_play(p.shotgun.speaker_live, sounds[randi() % sounds.size()], p.shotgun.speaker_live.volume_db - 2.0, p.shotgun.speaker_live.pitch_scale * 0.93)


## Everyone's machines, from the round manager hook: a new load. `left_over`: the barrels that still
## hold a shell from the last one.
func reload(left_over: Array) -> void:
	if failed or _table_frame == null:
		return
	if _reload == null and not _build_reload():
		return
	var gs = table.game_state()
	# The shell display comes up after 0.7 s and stays this long; then the gun's turn.
	await get_tree().create_timer(0.7 + gs.MAIN_sequence_visible_duration, false).timeout
	if not is_instance_valid(_reload) or failed or not table.in_match():
		return
	var d: Dictionary = _dressed.values()[0]
	var look := "colorblind" if table.vars().colorblind else "default"
	session.dev.log_debug("reload", "left over: %s" % [left_over])
	if true in left_over:
		session.dev.gun_snapshots("left_over", [0.16, 0.24, 0.3, 0.36, 0.55, 0.8])
	_reload.play(left_over, d.shell_branch.get("mat_unknown_" + look), d.shell_branch.get("mat_blank_" + look), _sounds, d.speakers[0][1] + SWING_DB)


func _build_reload() -> bool:
	if _dressed.is_empty():
		return false
	var d: Dictionary = _dressed.values()[0]
	var arms: Array = table.intermediary().roundManager.centerpiece.animators_arm
	if d.shell_branch == null or arms.size() < 2:
		session.log_line("no shells to load the gun with: it reloads unseen")
		return false
	var im = table.intermediary()
	_reload = TableReload.new()
	_reload.name = "blackout reload"
	_reload.gun = self
	_reload.body = im.globalparent_shotgun_main
	_reload.whole = im.globalparent_shotgun_main.mesh
	_reload.stock = _moved(_parts.stock, _within(im.globalparent_shotgun_main, _table_frame).affine_inverse() * _upright())
	_reload.clamp_arm = arms[1]
	_reload.tips_holder = _table_tips.get_parent()
	_reload.speaker = d.voice
	_table_frame.add_child(_reload)
	_reload.build(_moved(_parts.barrels, _upright()), _within(_table_tips.get_parent().get_parent(), _table_frame), d.shell_look)
	return true


# --- Both barrels ----------------------------------------------------------------------------------

## The next bang's recoil. The game plays it by name.
func _set_kick(d: Dictionary, both: bool) -> void:
	for k in d.kicks: # [library, name, the game's, both barrels']
		var a: Animation = k[3] if both else k[2]
		if k[0].get_animation(k[1]) != a:
			k[0].remove_animation(k[1])
			k[0].add_animation(k[1], a)


static func harder(a: Animation, back: float, up: float, longer: float) -> Animation:
	var out: Animation = a.duplicate(true)
	out.length = a.length * longer
	for t in a.get_track_count():
		var turns := String(a.track_get_path(t)).ends_with(":rotation")
		for k in range(a.track_get_key_count(t) - 1, -1, -1): # last first, so none pass each other
			out.track_set_key_value(t, k, a.track_get_key_value(t, k) * (up if turns else back))
			if a.track_get_key_time(t, k) > 0.05: # the jolt is as sudden, the way back is longer
				out.track_set_key_time(t, k, a.track_get_key_time(t, k) * longer)
	return out


func _dress_kick(p, d: Dictionary) -> void:
	for player in [p.shotgun.anim_recoil_firstperson, p.shotgun.anim_recoil_thirdperson]:
		var shared: AnimationLibrary = player.get_animation_library("")
		var own := AnimationLibrary.new()
		for name in shared.get_animation_list():
			var a: Animation = shared.get_animation(name)
			own.add_animation(name, a)
			if BOTH_KICK.has(String(name)):
				var by: Array = BOTH_KICK[String(name)]
				d.kicks.append([own, name, a, harder(a, by[0], by[1], by[2])])
		player.remove_animation_library("")
		player.add_animation_library("", own)
		_undo.append(func():
			if is_instance_valid(player):
				player.remove_animation_library("")
				player.add_animation_library("", shared))


func _both_go_off(p) -> void:
	var hit: int = p.shotgun.active_shooter_socket_target
	var shaken := []
	for q in table.all_props():
		if q == null or not q.is_active: # yours is the one camera that shows
			continue
		var close: bool = q == p or int(q.socket_number) == hit
		var by: Array = BOTH_SHAKE if close else WATCH_SHAKE
		shaken = [q.cam_shaker, q.cam_shaker.intensity, q.cam_shaker.duration]
		q.cam_shaker.intensity *= by[0]
		q.cam_shaker.duration *= by[1]
		shaken.append(not close)
	await get_tree().create_timer(0.1, false).timeout # when the game's bang comes
	if not shaken.is_empty() and is_instance_valid(shaken[0]) and shaken[3]:
		shaken[0].Shake() # the game only shakes the two of them
	if is_instance_valid(p):
		if _sounds.has(GunSounds.THUMP):
			_play(p.shotgun.speaker_live, _sounds[GunSounds.THUMP], p.shotgun.speaker_live.volume_db + BOTH_THUMP[0], BOTH_THUMP[1])
		p.shotgun.SmokeParticles()
	await get_tree().create_timer(1.0, false).timeout
	if not shaken.is_empty() and is_instance_valid(shaken[0]):
		shaken[0].intensity = shaken[1]
		shaken[0].duration = shaken[2]


static func _barrel_x(barrel: int) -> float:
	return CX + (AXIS_X if barrel == Barrels.RIGHT else -AXIS_X)


# --- Meshes --------------------------------------------------------------------------------------

## The model's parts (stock, barrels, tips, rim) by name, or nothing if it can't be read.
static func load_parts(path: String) -> Dictionary:
	var parts := {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return {}
	var root: Node = doc.generate_scene(state)
	if root == null:
		return {}
	for n in root.find_children("*", "", true, false):
		if n is MeshInstance3D and n.mesh != null:
			parts[String(n.name)] = n.mesh
		elif n is ImporterMeshInstance3D and n.mesh != null:
			parts[String(n.name)] = n.mesh.get_mesh()
	root.free()
	for mesh in parts.values():
		for i in mesh.get_surface_count():
			var m = mesh.surface_get_material(i)
			if m is BaseMaterial3D: # like the game's own gun
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				m.metallic = 0.0
	return parts if ["stock", "barrels", "tips", "rim"].all(func(k): return parts.has(k)) else {}


## glTF is Y up with the gun along -Z; the game's gun space is Z up with the gun along +Y.
static func _upright() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)


## `node`'s transform in the space of `ancestor`.
static func _within(node: Node3D, ancestor: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != ancestor and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Gives a node one of our parts, moved so it sits right whatever the node's own transform is.
func _wear(node: MeshInstance3D, part: String, place: Transform3D) -> void:
	var before := {"mesh": node.mesh, "over": []}
	for i in node.get_surface_override_material_count():
		before.over.append(node.get_surface_override_material(i))
	_undo.append(func():
		if is_instance_valid(node):
			node.mesh = before.mesh
			for i in before.over.size():
				node.set_surface_override_material(i, before.over[i]))
	node.mesh = _moved(_parts[part], place, part == "tips") if part != "" else null


static func _joined(a: Mesh, b: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for src in [a, b]:
		for i in src.get_surface_count():
			out.add_surface_from_arrays(src.surface_get_primitive_type(i), src.surface_get_arrays(i))
			out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(i))
	return out


## `fades`: with materials of its own that can be seen through (sawn-off tips grow back that way).
static func _moved(src: Mesh, by: Transform3D, fades := false) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		arrays[Mesh.ARRAY_VERTEX] = by * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for k in normals.size():
			normals[k] = (by.basis * normals[k]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(src.surface_get_primitive_type(i), arrays)
		var m := src.surface_get_material(i)
		if fades and m is BaseMaterial3D:
			m = m.duplicate()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS # like the game's
		out.surface_set_material(i, m)
	return out


func _dress_table() -> void:
	var im = table.intermediary()
	var frame: Node3D = im.globalparent_shotgun.get_node_or_null("shotgun main parent/" + FRAME)
	if frame == null:
		frame = im.globalparent_shotgun.get_node_or_null(FRAME)
	if frame == null:
		_fail("the table's shotgun changed shape (game update?)")
		return
	var up := _upright()
	# The cradle's arms hold the pump apart from the gun and slide it about, so nothing goes on it:
	# here the barrels are part of the body. The game shows, hides and fades the two together.
	_parts.whole = _joined(_parts.stock, _parts.barrels)
	_wear(im.globalparent_shotgun_main, "whole", _within(im.globalparent_shotgun_main, frame).affine_inverse() * up)
	_wear(im.globalparent_shotgun_forestock, "", up)
	_wear(im.globalparent_shotgun_cut_segment_mesh, "tips", _within(im.globalparent_shotgun_cut_segment_mesh, frame).affine_inverse() * up)
	_wear(im.globalparent_shotgun_window, "", up)
	_table_tips = im.globalparent_shotgun_cut_segment_mesh
	_table_frame = frame
	im.globalanimator_cut_segment.clear_caches() # it remembers the old mesh's material


func _dress_player(p) -> Dictionary:
	var top: Node3D = p.shotgun.localparent_shotgun
	var frame: Node3D = top.get_node_or_null(FRAME)
	var gun: Node3D = top.get_node_or_null(GUN)
	var out := {"rims": [], "shell": null, "inspected": -1, "shell_tracks": [], "quiet": 0.0, "hush": 0.0, "speakers": [], "both_for": 0.0, "second_type": "blank", "tips": null, "kicks": [], "shell_branch": null, "shell_look": {}}
	var pump: Node3D = gun.get_node_or_null(PUMP) if gun != null else null
	var fore: MeshInstance3D = pump.get_node_or_null("shotgun forestock") if pump != null else null
	var body: MeshInstance3D = gun.get_node_or_null("shotgun mesh_base/shotgun mesh_base") if gun != null else null
	var tips: MeshInstance3D = gun.get_node_or_null(TIPS + "/shotgun mesh_cut segment") if gun != null else null
	var window: MeshInstance3D = gun.get_node_or_null(WINDOW + "/shotgun window") if gun != null else null
	var shell: Node3D = gun.get_node_or_null(SHELL) if gun != null else null
	var sawn_off: MeshInstance3D = top.get_node_or_null("shotgun cut segment parent_separate/shotgun mesh_cut segment")
	if [fore, body, tips, window, shell, sawn_off].any(func(n): return n == null):
		_fail("the player's shotgun changed shape (game update?)")
		return out
	var up := _upright()
	_wear(body, "stock", _within(body, frame).affine_inverse() * up)
	_wear(fore, "barrels", _within(fore, frame).affine_inverse() * up)
	# In first person a separate prop falls off when you saw. Lay our tips where its own mesh is.
	var fallen: MeshInstance3D = top.get_parent().get_node_or_null(FP_FALLEN_TIPS)
	if fallen == null or fallen.mesh == null or tips.mesh == null:
		session.log_line("no falling piece to dress: sawing drops the pump gun's barrel")
	else:
		var shift := fallen.mesh.get_aabb().get_center() - tips.mesh.get_aabb().get_center()
		_wear(fallen, "tips", Transform3D(Basis.IDENTITY, shift) * _within(tips, frame).affine_inverse() * up)
	_wear(tips, "tips", _within(tips, frame).affine_inverse() * up)
	_wear(sawn_off, "tips", up) # its own space is the gun's
	_wear(window, "", up)
	for i in 2:
		var rim := MeshInstance3D.new()
		rim.name = "blackout rim %d" % i
		rim.mesh = _parts.rim
		rim.layers = fore.layers
		rim.transform = _within(pump, frame).affine_inverse() * Transform3D(up.basis, Vector3(_barrel_x(i), BREECH + 0.004, AXIS_Z))
		pump.add_child(rim)
		out.rims.append(rim)
		_undo.append(func():
			if is_instance_valid(rim):
				rim.queue_free())
	out.shell = shell
	out.tips = tips
	p.shotgun.localanimator_cut_segment.clear_caches()
	_dress_sounds(p, out)
	_dress_ejection(p, out)
	_dress_kick(p, out)

	var shell_rest := Transform3D(_within(shell, frame).basis, Vector3(CX, BREECH + SHELL_HALF, AXIS_Z))
	for n in shell.find_children("*", "", true, false):
		if "mat_unknown_default" in n and n.shell != null:
			out.shell_branch = n
			out.shell_look = {
				"mesh": n.shell.mesh, "brass": n.shell.get_surface_override_material(0), "look": n.mat_unknown_default,
				"rest": Transform3D(shell_rest.basis, Vector3(_barrel_x(0), BREECH + SHELL_HALF, AXIS_Z)) * _within(n.shell, shell),
			}
	var hinged := {
		PUMP: [_within(pump, frame), _within(pump.get_parent(), frame), 0.0],
		TIPS: [_within(tips.get_parent(), frame), _within(tips.get_parent().get_parent(), frame), 0.0],
		SHELL: [shell_rest, _within(shell.get_parent(), frame), EJECT],
	}
	for player in [p.shotgun.animator_shotgun, p.shotgun.animator_shotgun_thirdperson, p.item_interaction.animator_items_firstperson, p.item_interaction.animator_items_thirdperson]:
		_break_open_all(player, hinged, out.shell_tracks, p.get_instance_id())
	return out


# --- Animations -------------------------------------------------------------------------------------

## Gives this animator a library of its own (the game shares one between every player), with each
## animation that works the pump replaced by one that breaks the barrels open.
func _break_open_all(player: AnimationPlayer, hinged: Dictionary, shell_tracks: Array, who: int) -> void:
	var shared := player.get_animation_library("")
	var own := AnimationLibrary.new()
	for name in shared.get_animation_list():
		var a: Animation = shared.get_animation(name)
		var pump_track := -1
		for t in a.get_track_count():
			if String(a.track_get_path(t)).ends_with(PUMP + ":position"):
				pump_track = t
		if pump_track >= 0 and a.track_get_key_count(pump_track) > 0:
			a = a.duplicate(true)
			_break_open(a, pump_track, hinged, shell_tracks)
			var t := a.add_track(Animation.TYPE_METHOD)
			a.track_set_path(t, player.get_node(player.root_node).get_path_to(self))
			for s in swings(swing_keys(strokes_of(shared.get_animation(name), pump_track), a.length)):
				if s[0] < a.length:
					a.track_insert_key(t, s[0], {"method": &"_on_swing", "args": [who, s[1], s[2]]})
		own.add_animation(name, a)
	player.remove_animation_library("")
	player.add_animation_library("", own)
	_undo.append(func():
		if is_instance_valid(player):
			player.remove_animation_library("")
			player.add_animation_library("", shared))


static func _break_open(a: Animation, pump_track: int, hinged: Dictionary, shell_tracks: Array) -> void:
	var prefix := String(a.track_get_path(pump_track)).trim_suffix(PUMP + ":position")
	var swing := swing_keys(strokes_of(a, pump_track), a.length)
	for t in range(a.get_track_count() - 1, -1, -1): # the slides ours replace
		if String(a.track_get_path(t)) in [prefix + PUMP + ":position", prefix + WINDOW + ":position"]:
			a.remove_track(t)
	for node in hinged:
		var rest: Transform3D = hinged[node][0]
		var parent: Transform3D = (hinged[node][1] as Transform3D).affine_inverse()
		var position := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(position, NodePath(prefix + node + ":position"))
		var turn := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(turn, NodePath(prefix + node + ":quaternion"))
		if node == SHELL:
			shell_tracks.append([a, position])
		for key in swing:
			var here := parent * hinge(key[1], hinged[node][2]) * rest
			a.track_insert_key(position, key[0], here.origin)
			a.track_insert_key(turn, key[0], here.basis.get_rotation_quaternion())


static func strokes_of(a: Animation, pump_track: int) -> Array:
	return range(a.track_get_key_count(pump_track)).map(func(k):
		return [a.track_get_key_time(pump_track, k), a.track_get_key_value(pump_track, k).y])


## When the barrels start to move, from swing_keys(): [[time, opening?, seconds the pump's rack
## is hushed]]. Open and shut in one go is hushed throughout.
static func swings(keys: Array) -> Array:
	var out: Array = []
	for i in range(keys.size() - 1):
		var now: float = keys[i][1]
		var next: float = keys[i + 1][1]
		if (now == 0.0 and next > 0.0) or (now == 1.0 and next < 1.0):
			out.append([keys[i][0], next > now, SWING + HUSH_AFTER])
	for i in range(out.size() - 1):
		var gap: float = out[i + 1][0] - out[i][0]
		if gap < SWING + HUSH_AFTER + 0.3:
			out[i][2] = gap + 0.05
	return out


## The pump's strokes [[time, y]] as the barrels' swing [[time, 0 shut .. 1 open]].
static func swing_keys(strokes: Array, length: float) -> Array:
	var keys: Array = []
	for s in strokes:
		keys.append([s[0], 1.0 if PUMP_REST - s[1] >= PUMP_OPEN * 0.95 else 0.0])
	while keys.size() > 1 and keys[-1][1] > 0.0: # never end open (the beer's does, by a hair)
		keys.pop_back()
	var out: Array = [[0.0, keys[0][1]]]
	for i in range(1, keys.size()):
		var from: Array = keys[i - 1]
		var to: Array = keys[i]
		if from[1] == to[1]:
			continue
		# The game's stroke is the moment it's open (or starts to shut): swing up to it, or from it.
		var start: float = maxf(to[0] - SWING, out[-1][0]) if to[1] > 0.0 else from[0]
		var end: float = to[0] if to[1] > 0.0 else minf(from[0] + SWING, maxf(length, to[0]))
		for step in STEPS + 1:
			var x := float(step) / STEPS
			var eased := ease(x, 2.0) if to[1] > 0.0 else ease(x, 1.6)
			var t := lerpf(start, end, x)
			if t > out[-1][0] or step == 0:
				out.append([t, lerpf(from[1], to[1], eased)])
	return out


## How far something fixed to the barrels has moved when they're `open` (0..1), in gun space.
## `slides`: how far it comes out of the breech on the way (an inspected shell).
static func hinge(open: float, slides: float = 0.0) -> Transform3D:
	var out := Transform3D(Basis.IDENTITY, HINGE) * Transform3D(Basis(Vector3.RIGHT, -OPEN_ANGLE * open), Vector3.ZERO)
	return out * Transform3D(Basis.IDENTITY, -HINGE + Vector3(0, -slides * smoothstep(0.6, 1.0, open), 0))


# --- Sounds and shells ------------------------------------------------------------------------------

func _dress_sounds(p, d: Dictionary) -> void:
	for speaker in [p.shotgun.speaker_shotgun_foley_firstperson, p.shotgun.speaker_shotgun_foley_thirdperson,
			p.item_manager.speaker_fp_initial_interaction, p.item_manager.speaker_tp_initial_interaction]:
		var volume: float = speaker.volume_db
		d.speakers.append([speaker, volume])
		_undo.append(func():
			if is_instance_valid(speaker):
				speaker.volume_db = volume)
	d.voice = p.shotgun.speaker_shotgun_foley_firstperson


## An animation track calls this as the barrels start to open or shut.
func _on_swing(who: int, opening: bool, hush: float) -> void:
	if not _dressed.has(who) or _sounds.is_empty():
		return
	var d: Dictionary = _dressed[who]
	d.quiet = maxf(d.quiet, hush)
	session.dev.log_debug("swing", "%s for %s" % ["opens" if opening else "shuts", instance_from_id(who).user_name])
	GunSounds.swing(self, _sounds, opening, d.speakers[0][1] + SWING_DB, d.voice.bus)
	if opening and d.both_for > 0.0:
		d.both_for = 0.0
		_eject_second(d)


## Plays the way one of the game's speakers would.
func _play(like: AudioStreamPlayer2D, stream: AudioStream, volume_db: float, pitch := 1.0) -> void:
	GunSounds.speak(self, stream, volume_db, pitch, like.bus)


func _hush(d: Dictionary, delta: float) -> void:
	d.quiet = maxf(d.quiet - delta, 0.0)
	var hush := move_toward(d.hush, 1.0 if d.quiet > 0.0 else 0.0, delta / HUSH_FADE)
	if hush == d.hush:
		return
	d.hush = hush
	for s in d.speakers:
		if is_instance_valid(s[0]):
			s[0].volume_db = linear_to_db(maxf(db_to_linear(s[1]) * (1.0 - hush), 0.0001))


## Sawn-off tips fade back in. The game animates its one material; ours have three.
func _follow_fades(d: Dictionary) -> void:
	for tips in [d.tips, _table_tips]:
		if tips == null or not is_instance_valid(tips) or tips.mesh == null:
			continue
		var alpha: float = tips.mesh.surface_get_material(0).albedo_color.a
		for i in range(1, tips.mesh.get_surface_count()):
			tips.mesh.surface_get_material(i).albedo_color.a = alpha
	# The second shell lies there as long as the first.
	if d.has("second") and is_instance_valid(d.second) and d.second.visible:
		d.second.transparency = d.first.transparency
		if d.first.transparency >= 1.0:
			d.second.visible = false


## A second shell for when both barrels are fired: the game only throws one.
func _dress_ejection(p, d: Dictionary) -> void:
	d.flash = p.shotgun.muzzle_flash_plane.transform
	var flash: Node3D = p.shotgun.muzzle_flash_plane
	var was: Transform3D = flash.transform
	_undo.append(func():
		if is_instance_valid(flash):
			flash.transform = was)
	var ejector = p.get_parent().get_node_or_null("user_shell ejection")
	if ejector == null or ejector.shell_branch == null:
		session.log_line("no shell ejection to copy: both barrels throw one shell")
		return
	var second := MeshInstance3D.new()
	second.name = "blackout second shell"
	second.mesh = ejector.shell_branch.shell.mesh
	second.layers = ejector.shell_branch.shell.layers
	second.scale = ejector.shell_branch.get_parent().scale
	second.set_surface_override_material(0, ejector.shell_branch.shell.get_surface_override_material(0))
	second.visible = false
	ejector.shell_branch.get_parent().get_parent().add_child(second)
	d.ejector = ejector
	d.first = ejector.shell_branch.shell
	d.second = second
	_undo.append(func():
		if is_instance_valid(second):
			second.queue_free())


func _eject_second(d: Dictionary) -> void:
	if not d.has("second"):
		return
	await get_tree().create_timer(SWING + 0.06, false).timeout # a moment after the first
	if not is_instance_valid(d.second):
		return
	var branch = d.ejector.shell_branch
	var look: String = "mat_%s_%s" % [d.second_type, "colorblind" if table.vars().colorblind else "default"]
	var second: MeshInstance3D = d.second
	second.set_surface_override_material(1, branch.get(look))
	var a: Animation = d.ejector.animator_eject.get_animation("eject shell")
	var place := -1
	var turn := -1
	for t in a.get_track_count():
		if String(a.track_get_path(t)).ends_with(":position"):
			place = t
		elif String(a.track_get_path(t)).ends_with(":rotation"):
			turn = t
	if place < 0 or turn < 0:
		return
	second.transparency = 0.0
	second.visible = true
	var throw := create_tween()
	throw.tween_method(func(t: float):
		if is_instance_valid(second):
			var x := t / a.length
			second.position = a.value_track_interpolate(place, t) + Vector3(1.0, 0.0, -0.9) * x
			second.rotation = a.value_track_interpolate(turn, t) + Vector3(0.0, 1.3 * x, 0.0), 0.0, a.length, a.length)
	await get_tree().create_timer(0.6, false).timeout
	if is_instance_valid(d.ejector):
		var drops: Array = d.ejector.sounds_shelldrop
		_play(d.ejector.speaker_shell_drop, drops[randi() % drops.size()], d.ejector.speaker_shell_drop.volume_db - 1.0, randf_range(0.84, 0.92))
