## The Dentist's Mirror and the Toe Tag as things: their models and their moves. What they do is in test_russian_roulette.gd.
extends "res://tests/test_case.gd"

const Mirror = preload("res://mod/modes/russian_roulette/items/dentists_mirror.gd")
const Tag = preload("res://mod/modes/russian_roulette/items/toe_tag.gd")
const TagOnTable = preload("res://mod/modes/russian_roulette/items/tag_on_table.gd")
const Stage = preload("res://mod/sdk/gun/items/stage.gd")

const PLATE := 0.49 # the top of the table and the ring on it


func _act(script):
	var act = script.new()
	tree().root.add_child(act)
	ok(act.build(ProjectSettings.globalize_path("res://mod")), "the model loads")
	return act


## Every corner of everything under `root`, in its space.
func _corners(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != root:
			at = n.transform * at
			n = n.get_parent()
		for i in m.mesh.get_surface_count():
			out.append_array(at * (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


func _box(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


## What it takes up has to fit where the game puts an item: a beer can is 1.2 wide and 1.9 high.
func test_they_fit_on_the_table() -> void:
	for script in [Mirror, Tag]:
		var act = _act(script)
		var stood: Node3D = act.standing()
		var box := _box(_corners(stood))
		ok(box.size.x <= 1.3 and box.size.z <= 1.6 and box.size.y <= 2.1, "%s: %s" % [act.model(), box.size])
		ok(box.size.y >= 1.0, "and it's not lost on it: %s" % box.size)
		stood.free()
		act.free()


## The mirror's handle goes into the cup, not through its bottom.
func test_the_mirror_stands_in_its_cup() -> void:
	var act = _act(Mirror)
	var stood: Node3D = act.standing()
	var cup := _box(_corners(_only(stood, "cup")))
	var mirror := _box(_corners(_only(stood, "mirror")))
	ok(mirror.position.y > cup.position.y, "over the bottom: %.3f, %.3f" % [mirror.position.y, cup.position.y])
	ok(mirror.position.y < cup.end.y, "and in it")
	stood.free()
	act.free()


## A copy with only that part in it, where it stands.
func _only(stood: Node3D, part: String) -> Node3D:
	var root := Node3D.new()
	root.add_child(stood.get_node(part).duplicate())
	stood.add_child(root)
	return root


## Others see dull glass, and you only what you were told.
func test_the_glass_shows_what_it_was_told() -> void:
	Engine.time_scale = 6.0
	for told in [{"live": true}, {"live": false}, {}]:
		var act = _act(Mirror)
		act.theirs = told.is_empty()
		act.use(told)
		await tree().create_timer(1.5, false).timeout
		var shown := []
		for picture in ["live", "empty"]:
			if act.prop.get_node(picture).visible:
				shown.append(picture)
		eq(shown, [] if told.is_empty() else ["live" if told.live else "empty"], "told %s" % told)
		await tree().create_timer(act.seconds(), false).timeout
		ok(not act.prop.visible and not act.prop.get_node("live").visible and not act.prop.get_node("empty").visible, "and it's all put away after")
		ok(act.hold.position.is_zero_approx(), "the gun too")
		act.free()
	Engine.time_scale = 1.0


## For someone else it stays over the barrel, or nobody across the table would see it.
func test_the_others_see_the_mirror_over_the_gun() -> void:
	for at in [Mirror.THEIR_TAPS, Mirror.THEIR_HELD]:
		ok(at.y >= 0.7, "%s" % at)


## The string is held by its end, and that's where the loop ends in the model.
func test_the_tag_hangs_from_the_end_of_its_string() -> void:
	var act = _act(Tag)
	var held: Node3D = act.held()
	near(_box(_corners(held)).end.y, Tag.PIVOT.y, "the top of the loop", 0.06)
	held.free()
	act.free()


func _seat(x: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, x), Vector3.ZERO)


## In front of them it lies on the ring: not in it, and not over it.
func test_the_tag_lies_on_the_table() -> void:
	var act = _act(Tag)
	var held: Node3D = act.held()
	var there := Transform3D(Stage.FACING * Basis(Vector3.UP, TagOnTable.TURNED) * Tag.lying() * Basis().scaled(Vector3.ONE * TagOnTable.SIZE), TagOnTable.WHERE)
	var box := _box(there * _corners(held))
	ok(box.position.y >= PLATE - 0.03 and box.position.y <= PLATE + 0.03, "its lowest corner: %.3f" % box.position.y)
	ok(box.end.y <= PLATE + 0.3, "and it's flat: %.3f" % box.end.y)
	ok(box.end.z < Stage.ON_TABLE.z - 0.35, "a penny lands next to it, not on it: %.3f" % box.end.z)
	ok((there.basis * Vector3.UP).x < -0.9, "its top's away from whoever sits there")
	ok((there.basis * Vector3.BACK).y > 0.9, "and NEXT is up")
	held.free()
	act.free()


## It starts where it was held and ends where it lies, whoever threw it.
func test_the_tag_flies_there_over_everything() -> void:
	var from := Transform3D(Basis(Vector3.UP, 0.4), Vector3(8, 3.5, 1))
	for turn in [PI / 2, PI, -PI / 2]:
		var there: Transform3D = _seat(turn) * Transform3D(Stage.FACING * Tag.lying(), TagOnTable.WHERE)
		ok(Tag.flight(from, there, 0.0).is_equal_approx(from), "from the hand")
		ok(Tag.flight(from, there, 1.0).is_equal_approx(there), "to its place")
		for i in range(1, 8): # after that it's past the gun, coming down
			ok(Tag.flight(from, there, i / 10.0).origin.y > 1.4, "over the gun at %.1f: %.2f" % [i / 10.0, Tag.flight(from, there, i / 10.0).origin.y])
