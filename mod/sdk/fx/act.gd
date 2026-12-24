## An item being used: its model, its moves and its sounds. The game and the preview app
## (tools/showcase_act.gd) play the same one, so nothing here knows about the match.
##
## It plays on a stage, which is this node's own space, in the game's units (a beer can is 1.2 wide):
##   HANDS  in front of whoever uses it: +X is their right, +Y up, +Z towards them. The gun is at the
##          middle, its muzzle to the left. What's in view is about 6 wide and 3.4 high.
##   TABLE  on the table for everyone to see, from all sides and about 35 degrees up. The origin is on
##          its top.
##
## Extend it with the model's name, LAYERS, and use(). `prop` is the thing itself; move that and `hold`,
## and leave them how you found them.
extends Node3D

const Model = preload("model.gd")
const Layers = preload("sound_layers.gd")

const HANDS := "hands"
const TABLE := "table"

var gun                    # the gun on this stage, or null. It follows `hold`: never move it yourself.
var hold := Node3D.new()   # where the gun is held; it starts at the origin, not turned: muzzle to -X
var prop := Node3D.new()   # what's being used, around its own middle. Hidden while nothing happens.
var theirs := false        # HANDS: somebody else is using it and you're watching. Everyone should see what it is, from all sides.
var parts := {}            # object name in the model -> [mesh, where it stands in it]
var bus := &"Master"
var volume_db := 0.0

var _streams := {}


# --- What an item fills in ----------------------------------------------------------------------------------

## Its file in assets/.
func model() -> String:
	return ""


## {name: layers} for sound(). See sound_layers.gd.
func sounds() -> Dictionary:
	return {}


func stage() -> String:
	return HANDS


## How long use() takes. The game waits this long before anything else happens.
func seconds() -> float:
	return 2.5


## Puts the model's parts into `prop`, ready for use().
func assemble() -> void:
	for name in parts:
		add(prop, name)


## A new copy of it standing on the table, as it does until it's used: only MeshInstance3Ds under one Node3D,
## the bottom at the origin.
func standing() -> Node3D:
	var root := Node3D.new()
	for name in parts:
		add(root, name)
	return root


## What others see in your hand on the way to being used, around the same middle as `prop`. Null: the whole of
## standing(), in the hand that holds a can. Else it's the hand for smaller things, and grip() says where in it.
func held() -> Node3D:
	return null


## Where `prop` is in that hand, "L" or "R", in the hand's own space (new_item.gd): -X is where the fingers point, +Y up.
func grip(_side: String) -> Transform3D:
	return Transform3D.IDENTITY


## Held between finger and thumb. Only the right hand can; the left one, which may take it out of the briefcase, can't.
func pinched() -> bool:
	return false


## The hand others take it with: "L" or "R".
func taken_with() -> String:
	return "R" if pinched() else "L"


## How high the hand that takes it is over the floor: the plate's at 0.49, and a can's held at this.
func reach() -> float:
	return 1.503


## Is the gun on the stage with it?
func with_gun() -> bool:
	return stage() == HANDS


## Plays it. `result` is what the host decided, for the items that can go more than one way.
func use(_result: Dictionary) -> void:
	pass


## When to look, in seconds into use(), for the preview's stills.
func moments() -> Array:
	return [seconds() * 0.5]


## What use() can be given, for the preview to go through.
func results() -> Array:
	return [{}]


# --- For whoever plays it ------------------------------------------------------------------------------------

## False if the model can't be loaded. `folder`: the mod's. Without its sounds it's silent.
func build(folder: String) -> bool:
	parts = Model.load_parts(folder.path_join("assets").path_join(model()))
	if parts.is_empty():
		return false
	add_child(hold)
	add_child(prop)
	prop.hide()
	assemble()
	_streams = Layers.load_all(sounds(), folder.path_join("assets"))
	return true


# --- For use() -------------------------------------------------------------------------------------------------

## A part of the model on `parent`, where it stands in the model.
func add(parent: Node3D, name: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = parts[name][0]
	m.position = parts[name][1]
	parent.add_child(m)
	return m


func sound(name: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.is_empty():
		Layers.play(self, _streams, sounds()[name], volume_db + db, bus, pitch)


func wait(for_seconds: float) -> void:
	await get_tree().create_timer(for_seconds, false).timeout


## Moves something to a place and turn (radians, YXZ), easing in and out. Awaiting it is optional.
func move(what: Node3D, to: Vector3, turned: Vector3, in_seconds: float, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	var tw := create_tween().set_parallel().set_trans(trans).set_ease(ease)
	tw.tween_property(what, "position", to, in_seconds)
	tw.tween_property(what, "rotation", turned, in_seconds)
	await tw.finished
