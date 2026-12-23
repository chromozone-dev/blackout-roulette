## A new item that's used the way its act (sdk/fx/act.gd) plays it: stage.gd puts it on. On top of what every
## spec has (new_item.gd): act (its script) and sounds_like (the game's item that sounds like it when it's picked
## up and put down).
extends "new_item.gd"

const Stage = preload("stage.gd")

var act # one for the whole table: only one item is used at a time

var _all: ArrayMesh   # the whole thing, as it stands
var _table: ArrayMesh # bottom aligned with the beer's
var _hand: ArrayMesh  # centred like it


func _setup(_args: Dictionary) -> void:
	act = spec.act.new()
	act.name = key
	if not act.build(_assets.get_base_dir()):
		failed = "couldn't load assets/%s" % act.model()
		return
	var stood: Node3D = act.standing()
	_all = merged(stood)
	stood.free()


func node() -> Node:
	return act


func _fit(beer: Mesh) -> void:
	var b := beer.get_aabb()
	var ours := _all.get_aabb()
	_table = _shifted(_all, b.position.y - ours.position.y)
	_hand = _shifted(_all, b.get_center().y - ours.get_center().y)


func _dress(body: MeshInstance3D, _root: Node3D) -> void:
	_wear(body, _table)


func _set_sounds(entry, others: Array) -> void:
	for other in others:
		if other.id == int(spec.sounds_like):
			for sound in ["sound_pick_up_fp", "sound_place_down_fp", "sound_pick_up_tp", "sound_place_down_tp"]:
				entry.set(sound, other.get(sound))
	var silence := AudioStreamWAV.new() # the act makes its own noise; the game always plays something here
	silence.data = PackedByteArray([0, 0, 0, 0])
	entry.sound_initial_interaction_fp = silence
	entry.sound_initial_interaction_tp = silence


## The game waits for its use animation to end. There's nothing in ours: it only lasts as long as the act.
func _equip(p, fp_player: AnimationPlayer, tp_player: AnimationPlayer) -> void:
	_put_in_hands(p, _hand)
	var wait := Animation.new()
	wait.length = Stage.length_of(act)
	for pair in [[fp_player, FP_ANIM % id], [tp_player, TP_ANIM % id]]: # each library is shared by all players
		if not pair[0].has_animation(pair[1]):
			pair[0].get_animation_library("").add_animation(pair[1], wait)


## Everything under `root` as one mesh, with the materials it has.
static func merged(root: Node3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != root:
			at = n.transform * at
			n = n.get_parent()
		for i in m.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(m.mesh, i, at)
			st.commit(out)
			out.surface_set_material(out.get_surface_count() - 1, m.get_active_material(i))
	return out
