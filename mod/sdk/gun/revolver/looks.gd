## Puts the revolver in the game's shotgun's place: one on the table (table_gun.gd) and one in every
## player's hands (held.gd). The shotgun's nodes stay and the game goes on hiding, showing and fading
## them; they just can't be seen or heard, and the revolver hangs from them.
##
## Or, with `each_their_own`, there's none in the middle: everyone's lies next to them (own.gd), and the gamemode says
## what's done with it.
extends Node

const OwnLibrary = preload("../../fx/own_library.gd")
const Held = preload("held.gd")
const Own = preload("own.gd")
const TableGun = preload("table_gun.gd")

var session # sdk/session.gd
var about := "PULL THE TRIGGER ON YOURSELF." # what it says when you point at it
var each_their_own := false

var _table: TableGun
var _held := {}  # props instance id -> Held
var _undo: Array = []
var _lit := {}   # what we've hidden -> the layers it was on
var _failed := false
var _cleared := false


func _process(_delta: float) -> void:
	if _failed or not session.table.in_match():
		return
	if each_their_own:
		_clear_the_middle()
	elif _table == null:
		_table = TableGun.new()
		if not _put(_table, session.table.intermediary().globalparent_shotgun_main) or not _table.settle(self):
			_fail("the table's shotgun")
			return
	for p in session.table.all_props():
		if p == null or not p.is_node_ready() or _held.has(p.get_instance_id()):
			continue
		var h: Held = Own.new() if each_their_own else Held.new()
		_held[p.get_instance_id()] = h
		if not _put(h, p.shotgun.localparent_shotgun) or not h.settle(self, p):
			_fail("%s's shotgun" % p.user_name)
			return


func _put(thing: Node3D, parent: Node3D) -> bool:
	parent.add_child(thing)
	forget(thing)
	return thing.build(session.base_dir)


func _fail(what: String) -> void:
	_failed = true
	session.log_line("the revolver's looks FAILED on %s (game update?). It plays the same with the game's shotgun." % what)
	_restore()


## Puts the shotgun back.
func remove() -> void:
	_restore()
	queue_free()


func _restore() -> void:
	_undo.reverse()
	for f in _undo:
		f.call()
	_undo.clear()
	_lit.clear()


## No gun there, and nothing to point at.
func _clear_the_middle() -> void:
	if _cleared:
		return
	_cleared = true
	var im = session.table.intermediary()
	TableGun.hide_the_shotgun(self)
	var collider: Node3D = im.intbranch_shotgun.get_parent()
	change(collider, "position", collider.position + Vector3.DOWN * 50.0)


# --- For the two of them ------------------------------------------------------------------------------------

## The game shows and hides its things itself, so this takes them off every layer instead.
func hide_mesh(node: Node) -> void:
	if node is GeometryInstance3D and node.layers != 0:
		_lit[node] = node.layers
		change(node, "layers", 0)


## What light falls on something of the game's, also if we've hidden it: for things of yours that lie next to it.
func layers_of(node: GeometryInstance3D) -> int:
	return _lit.get(node, node.layers)


## Something of ours in the game's scene: it goes when the revolver does.
func forget(node: Node) -> void:
	_undo.append(func():
		if is_instance_valid(node):
			node.queue_free())


func hush(speaker: Node) -> void:
	change(speaker, "volume_db", -80.0)


func change(node: Node, property: String, to) -> void:
	var was = node.get(property)
	node.set(property, to)
	_undo.append(func():
		if is_instance_valid(node):
			node.set(property, was))


## Calls `edit` on this player's own copy of the animation named.
func own_animation(player: AnimationPlayer, name: String, edit: Callable) -> bool:
	if not player.has_animation(name):
		return false
	return OwnLibrary.give(player, _undo, func(n, a):
		if String(n) != name:
			return a
		a = a.duplicate(true)
		edit.call(a)
		return a) != null


# --- What happens, from the gamemode -------------------------------------------------------------------------

func load_up(lives: int) -> void:
	if not _failed and _table != null:
		_table.load_up(lives)


## This player's own (own.gd), or null: it's not each_their_own, or something's missing.
func own(socket: int) -> Own:
	var p = session.table.props(socket)
	return _held.get(p.get_instance_id()) as Own if p != null and not _failed else null


func move(props, what: String) -> void:
	if not _failed and _held.has(props.get_instance_id()):
		_held[props.get_instance_id()].move(what)


func pull(socket: int, live: bool) -> void:
	var p = session.table.props(socket)
	if not _failed and p != null and _held.has(p.get_instance_id()):
		_held[p.get_instance_id()].pull_trigger(live)


## An item's act borrows the revolver this player is about to pick up: it follows `hold` until this is called again
## with null. Returns it, or null if there's none.
func lend(props, hold: Node3D):
	var h = _held.get(props.get_instance_id())
	if _failed or h == null:
		return null
	h.lend(hold)
	return h
