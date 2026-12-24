## What everyone has in front of them (../rules/item_round.gd's items), and the acts for when it's used (../items). cups.gd
## says when.
extends Node3D

const Table = preload("../../../sdk/table.gd")
const Items = preload("../items/catalog.gd")
const CupAct = preload("../items/cup_act.gd")
const ACTS := {
	Items.PEEPHOLE: preload("../items/peephole.gd"),
	Items.RABBITS_FOOT: preload("../items/rabbits_foot.gd"),
	Items.PLIERS: preload("../items/pliers.gd"),
}

## In a player's own space (sdk/table.gd's seat_of()): on their right, the pot is on their left. Clear of where their cup lies
## after a call.
const PLACES := [Vector3(7.5, 0.5, -2.95), Vector3(7.5, 0.5, -4.85)]
const FACING := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))

const HIGH := 6.5      # they drop out of the dark over the table
const TUMBLE := Vector3(0.5, 0.9, -0.35)
const HOP := 0.16

## Seconds.
const FALL := 0.34
const NEXT := 0.15     # after the one before
const SETTLE := 0.22
const PICK_UP := 0.24

var session
var layers := 1:       # what light falls on them
	set(v):
		layers = v
		for key in _spare:
			for act in _spare[key]:
				act.layers = v
var _lying := {}       # socket -> {key: [Node3D, which place]}
var _spare := {}       # key -> [CupAct], built and not in use
var _out: Array = []   # the ones used in this hand: what they've left on the table is still there


## False if a model can't be loaded.
func setup() -> bool:
	for key in ACTS:
		_spare[key] = []
		if not _build(key):
			return false
	return true


func _build(key: String) -> bool:
	var act: CupAct = ACTS[key].new()
	add_child(act)
	if not act.build(session.base_dir):
		act.free()
		return false
	act.layers = layers
	_spare[key].append(act)
	return true


# --- Lying there -----------------------------------------------------------------------------------------------------

## Only these stay: {socket: [keys]}.
func keep(items: Dictionary) -> void:
	for s in _lying:
		for key in _lying[s].keys():
			if not key in items.get(s, []):
				_lying[s][key][0].queue_free()
				_lying[s].erase(key)


## They've left.
func clear(socket: int) -> void:
	for it in _lying.get(socket, {}).values():
		it[0].queue_free()
	_lying.erase(socket)


## And these are new: {socket: [keys]}. Returns when they lie there.
func hand_out(given: Dictionary) -> void:
	var nth := 0
	for s in given:
		for key in given[s]:
			var thing := _lay(s, key)
			if thing != null:
				_drop(thing, key, nth * NEXT)
				nth += 1
	if nth > 0:
		await _wait((nth - 1) * NEXT + FALL + SETTLE)


func _lay(socket: int, key: String) -> Node3D:
	var p = session.table.props(socket)
	var theirs: Dictionary = _lying.get(socket, {})
	var free: Array = range(PLACES.size()).filter(func(i): return not theirs.values().any(func(it): return it[1] == i))
	if p == null or theirs.has(key) or free.is_empty() or not ACTS.has(key) or (_spare[key].is_empty() and not _build(key)):
		return null
	_spare[key][0].bus = p.shotgun.speaker_live.bus
	var thing: Node3D = _spare[key][0].standing()
	add_child(thing)
	thing.global_transform = Table.seat_of(p) * Transform3D(FACING, PLACES[free[0]])
	for m in thing.find_children("*", "MeshInstance3D", true, false):
		m.layers = layers
	theirs[key] = [thing, free[0]]
	_lying[socket] = theirs
	return thing


func _drop(thing: Node3D, key: String, later: float) -> void:
	var lies := thing.transform
	thing.hide()
	await _wait(later)
	if not is_instance_valid(thing):
		return
	thing.show()
	var act: CupAct = _spare[key][0] if not _spare[key].is_empty() else null
	var tw := thing.create_tween()
	tw.tween_method(func(k: float):
		thing.transform = Transform3D(lies.basis * Basis.from_euler(TUMBLE * (1.0 - k)), lies.origin + Vector3(0, HIGH * (1.0 - k * k), 0)), 0.0, 1.0, FALL)
	if act != null:
		tw.tween_callback(func(): act.sound("down"))
	tw.tween_method(func(k: float): thing.position.y = lies.origin.y + HOP * 4.0 * k * (1.0 - k), 0.0, 1.0, SETTLE * 0.7)


## They've picked it up: it isn't there any more.
func take(socket: int, key: String) -> void:
	if not _lying.get(socket, {}).has(key):
		return
	var thing: Node3D = _lying[socket][key][0]
	_lying[socket].erase(key)
	var from := thing.position
	var out := Vector3(from.x, 0, from.z).normalized() # towards them
	var tw := thing.create_tween()
	tw.tween_method(func(k: float): thing.position = from + out * 2.6 * k * k + Vector3(0, 1.3 * k, 0), 0.0, 1.0, PICK_UP)
	tw.tween_callback(thing.queue_free)


## Where it is on this camera's screen. Empty if it isn't there.
func on_screen(socket: int, key: String, camera: Camera3D) -> Rect2:
	var out := Rect2()
	if camera == null or not _lying.get(socket, {}).has(key):
		return out
	for m in _lying[socket][key][0].find_children("*", "MeshInstance3D", true, false):
		var box: AABB = m.mesh.get_aabb()
		for i in 8:
			var at: Vector3 = m.global_transform * box.get_endpoint(i)
			if camera.is_position_behind(at):
				return Rect2()
			var p := camera.unproject_position(at)
			out = Rect2(p, Vector2.ZERO) if out == Rect2() else out.expand(p)
	return out


# --- Being used -----------------------------------------------------------------------------------------------------------

## One that isn't being used yet in this hand: the pieces the others left stay where they are.
func act_of(key: String) -> CupAct:
	if not ACTS.has(key) or (_spare[key].is_empty() and not _build(key)):
		return null
	var act: CupAct = _spare[key].pop_back()
	_out.append(act)
	return act


## A new hand: the table's clear again.
func tidy() -> void:
	for act in _out:
		act.tidy()
		for key in ACTS:
			if act.get_script() == ACTS[key]:
				_spare[key].append(act)
	_out.clear()


## This one's done for: whoever's cup it was used at left meanwhile.
func scrap(act: CupAct) -> void:
	_out.erase(act)
	act.queue_free()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
