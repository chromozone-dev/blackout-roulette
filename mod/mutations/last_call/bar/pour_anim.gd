## Pouring a drink out (sdk/gun/discard.gd), as the player and everyone else see it. Built from the
## item's own use animation (or the beer's): the start (picked up, lid off) and the end (tossed
## aside, hands back home) stay; in between it's tipped over instead of drunk.
##
## Player space: they face -X, +Z is their left. First person pours to the right of the view;
## third person holds it out over the left side of the table.
extends RefCounted

## The game plays "use item id <n>": a drink poured out is this plus its id.
const ID_BASE := 100
const FP_ANIM := "use item id %d first person"
const TP_ANIM := "use item id %d third person"
const FP_ITEMS := "user first person view/items"
const TP_DETACHED := "user third person view/user detatched meshes"

## Tipped over between these; assets/src/item_sounds.py (POUR) uses the same times.
const TIP := [0.62, 0.86]
const FLOW := [0.84, 1.28]
const DREGS := 0.05
## The use animation's keys in here are replaced (first person / third person).
const FP_REPLACE := [0.4, 1.6]
const TP_REPLACE := [0.1, 1.44]
const FP_POS := [Vector3(11.7, 5.3, -0.2), Vector3(11.8, 5.75, -0.45)] # upright, tipped
const FP_ROT := [Vector3(-0.25, -0.1, 0), Vector3(-2.1, 0, 0)]
const TP_POS := [Vector3(12.7, 4.0, 2.5), Vector3(12.7, 4.6, 2.8)]
const TP_TIP := 2.1
## The beer animation's hand pose at this time holds the can upright.
const TP_UPRIGHT_AT := 0.35
const FLOOR_Y := -5.9


## The stream, hidden, plus the two animations (once: every player shares the library).
##   fp_prop, held: the container in first person and in the third-person hand; neck: how wide
##   its opening is; fp_src, tp_src: the item's own use animations. Returns "" or what went wrong.
static func install(inst: Node, fp_player: AnimationPlayer, tp_player: AnimationPlayer, id: int,
		fp_prop: MeshInstance3D, held: Node3D, colour: Color, neck: float, fp_src: Animation, tp_src: Animation) -> String:
	var stream_name := "pour %d" % id
	var detached: Node3D = inst.get_node_or_null(TP_DETACHED)
	if detached == null:
		return "the player scene changed shape (game update?)"
	_add_stream(fp_prop.get_parent(), stream_name, fp_prop, colour, 0.35)
	_add_stream(detached, stream_name, held, colour, 0.12)
	var pour_id := ID_BASE + id
	if not fp_player.has_animation(FP_ANIM % pour_id):
		var top: float = fp_prop.mesh.get_aabb().end.y
		var lip: Vector3 = FP_POS[1] + Basis.from_euler(FP_ROT[1]) * Vector3(0, top, -neck)
		var a := _first_person(fp_src, "%s:" % fp_prop.name)
		_flow(a, "../../%s/%s" % [FP_ITEMS, stream_name], lip)
		fp_player.get_animation_library("").add_animation(FP_ANIM % pour_id, a)
	if not tp_player.has_animation(TP_ANIM % pour_id):
		var hand := _hand_of(held)
		if hand == null:
			return "couldn't find the hand that holds it"
		var a: Animation = tp_src.duplicate(true)
		var lip := _third_person(a, hand, held, neck)
		if lip == Vector3.INF:
			return "the beer's animation changed (game update?)"
		_flow(a, "../../%s/%s" % [TP_DETACHED, stream_name], lip)
		tp_player.get_animation_library("").add_animation(TP_ANIM % pour_id, a)
	return ""


static func _first_person(src: Animation, prop: String) -> Animation:
	var a: Animation = src.duplicate(true)
	for t in a.get_track_count():
		var path := String(a.track_get_path(t))
		if path.ends_with("camera main parent:rotation"):
			_clear(a, t, 0.01, 99.0) # don't lean back: nobody's drinking
		elif path.ends_with(prop + "position"):
			_replace(a, t, FP_REPLACE, FP_POS[0], FP_POS[1])
		elif path.ends_with(prop + "rotation"):
			_replace(a, t, FP_REPLACE, FP_ROT[0], FP_ROT[1])
	_empty_in_time(a)
	return a


## Returns where the drink leaves the container, in the player's space.
static func _third_person(a: Animation, hand: Node3D, held: Node3D, neck: float) -> Vector3:
	var pos_track := -1
	var rot_track := -1
	for t in a.get_track_count():
		var path := String(a.track_get_path(t))
		if path.ends_with("main parent hand L:position"):
			pos_track = t
		elif path.ends_with("main parent hand L:rotation"):
			rot_track = t
		elif path.contains("/user model secondary parent:"):
			_clear(a, t, 0.4, 1.3) # head up, not tipped back
	if pos_track < 0 or rot_track < 0:
		return Vector3.INF
	var upright := Basis.IDENTITY
	for k in a.track_get_key_count(rot_track):
		if absf(a.track_get_key_time(rot_track, k) - TP_UPRIGHT_AT) < 0.02:
			upright = Basis.from_euler(a.track_get_key_value(rot_track, k))
	var grip: Transform3D = hand.global_transform.affine_inverse() * held.global_transform
	# Stand the container up straight first: the pose in the can's animation leans a little.
	var up: Vector3 = (upright * grip.basis).y.normalized()
	if up.dot(Vector3.UP) < 0.999 and up.dot(Vector3.UP) > -0.999:
		upright = Basis(up.cross(Vector3.UP).normalized(), up.angle_to(Vector3.UP)) * upright
	_replace(a, pos_track, TP_REPLACE, TP_POS[0], TP_POS[1])
	_clear(a, rot_track, TP_REPLACE[0], TP_REPLACE[1])
	# Turning is keyed in small steps: Euler angles don't blend along the shortest way.
	var last: Vector3 = a.track_get_key_value(rot_track, 0)
	var from := Quaternion(Basis.from_euler(last))
	var to := Quaternion(upright.orthonormalized())
	for i in range(1, 7):
		last = _near(Basis(from.slerp(to, i / 6.0)).get_euler(), last)
		a.track_insert_key(rot_track, 0.35 * i / 6.0, last)
	a.track_insert_key(rot_track, TIP[0], last)
	for i in range(1, 9):
		last = _near((Basis(Vector3.RIGHT, TP_TIP * i / 8.0) * upright).get_euler(), last)
		a.track_insert_key(rot_track, lerpf(TIP[0], TIP[1], i / 8.0), last)
	a.track_insert_key(rot_track, FLOW[1], last)
	for k in a.track_get_key_count(rot_track): # the toss, from the angle we end up at
		if a.track_get_key_time(rot_track, k) > FLOW[1] + 0.01:
			last = _near(a.track_get_key_value(rot_track, k), last)
			a.track_set_key_value(rot_track, k, last)
	_empty_in_time(a)
	var top: float = held.mesh.get_aabb().end.y
	var tipped := Basis(Vector3.RIGHT, TP_TIP) * upright
	var mouth: Vector3 = TP_POS[1] + tipped * (grip * Vector3(0, top, 0))
	return mouth + Basis(Vector3.RIGHT, TP_TIP) * Vector3(0, 0, neck) # over the lower edge


## `angles` shifted by whole turns to be as close as possible to `last`.
static func _near(angles: Vector3, last: Vector3) -> Vector3:
	for i in 3:
		angles[i] += roundf((last[i] - angles[i]) / TAU) * TAU
	return angles


static func _clear(a: Animation, track: int, from: float, to: float) -> void:
	for k in range(a.track_get_key_count(track) - 1, -1, -1):
		var at := a.track_get_key_time(track, k)
		if at >= from and at <= to:
			a.track_remove_key(track, k)


static func _replace(a: Animation, track: int, window: Array, upright: Vector3, tipped: Vector3) -> void:
	_clear(a, track, window[0], window[1])
	a.track_insert_key(track, TIP[0], upright)
	a.track_insert_key(track, TIP[1], tipped)
	a.track_insert_key(track, FLOW[1], tipped)


## The container's liquid runs out while it's tipped, not at the lips.
static func _empty_in_time(a: Animation) -> void:
	for t in a.get_track_count():
		if not String(a.track_get_path(t)).ends_with("/liquid:fill"):
			continue
		var full: float = a.track_get_key_value(t, 0)
		var last := a.track_get_key_count(t) - 1
		var refill: float = a.track_get_key_time(t, last) if a.track_get_key_value(t, last) == full else -1.0
		_clear(a, t, 0.0, 99.0)
		a.track_insert_key(t, 0.0, full)
		a.track_insert_key(t, FLOW[0], full)
		a.track_insert_key(t, FLOW[1], DREGS)
		if refill > FLOW[1]:
			a.track_insert_key(t, refill - 0.01, DREGS)
			a.track_insert_key(t, refill, full)


## The stream grows down from the lip, then falls away from it as it ends.
static func _flow(a: Animation, node: String, lip: Vector3) -> void:
	var length := lip.y - FLOOR_Y
	var tracks := {
		":visible": [[0.0, false], [FLOW[0], true], [FLOW[1] + 0.12, false]],
		":position": [[0.0, lip], [FLOW[1], lip], [FLOW[1] + 0.12, lip - Vector3(0, length * 0.8, 0)]],
		":scale": [[0.0, Vector3(1, 0.02, 1)], [FLOW[0], Vector3(1, 0.02, 1)], [FLOW[0] + 0.14, Vector3(1, length, 1)],
			[FLOW[1], Vector3(0.6, length, 0.6)], [FLOW[1] + 0.12, Vector3(0.3, length * 0.2, 0.3)]],
	}
	for property in tracks:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(node + property))
		if property == ":visible":
			a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
		for k in tracks[property]:
			a.track_insert_key(t, k[0], k[1])


static func _add_stream(parent: Node, name: String, like: GeometryInstance3D, colour: Color, glow: float) -> void:
	if parent.get_node_or_null(NodePath(name)) != null:
		return
	var holder := Node3D.new()
	holder.name = name
	holder.visible = false
	var mesh := CylinderMesh.new() # one unit long, hanging from the holder
	mesh.top_radius = 0.1
	mesh.bottom_radius = 0.055
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.15
	m.emission_enabled = true # thin, and in a dark room: it needs a little light of its own
	m.emission = colour
	m.emission_energy_multiplier = glow
	mesh.material = m
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.position.y = -0.5
	body.layers = like.layers
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(body)
	parent.add_child(holder)


static func _hand_of(held: Node) -> Node3D:
	var n := held
	while n != null and String(n.name) != "main parent hand L":
		n = n.get_parent()
	return n as Node3D
