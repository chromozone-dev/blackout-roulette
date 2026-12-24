## The dice cup and the dice on the table (modes/liars_dice/table): which way up, and how they lie.
extends "test_case.gd"

const Die = preload("res://mod/modes/liars_dice/table/die.gd")
const Cup = preload("res://mod/modes/liars_dice/table/cup.gd")
const Cups = preload("res://mod/modes/liars_dice/table/cups.gd")
const Model = preload("res://mod/sdk/fx/model.gd")
const Poses = preload("res://mod/sdk/fx/poses.gd")
const Looks = preload("res://mod/sdk/gun/revolver/looks.gd")
const TableGun = preload("res://mod/sdk/gun/revolver/table_gun.gd")
const Held = preload("res://mod/sdk/gun/revolver/held.gd")

const SEEDS := 400


func test_the_value_asked_for_is_up() -> void:
	for value in range(1, 7):
		for i in 12:
			var turned := Die.way_up(value, TAU * i / 12.0)
			near((turned * Die.FACES[value]).y, 1.0, "%d points up, turned %d" % [value, i])
			eq(Die.value_of(turned), value)
			near(turned.determinant(), 1.0, "it's turned, not mirrored")


func test_opposite_sides_add_up_to_seven() -> void:
	for value in range(1, 7):
		eq(Die.FACES[7 - value], -Die.FACES[value], "across from %d" % value)
		eq(Die.value_of(Basis(Vector3.RIGHT, PI) * Die.way_up(value)), 7 - value, "upside down")


## The cup itself, with the real model (and silent: the game's sounds aren't here).
func test_only_known_values_can_be_seen() -> void:
	var cup := Cup.new()
	ok(cup.build(ProjectSettings.globalize_path("res://mod")), "the model loads")
	cup.put([0, 0, 0, 0], 5)
	cup.peeked = 1.0
	ok(cup.dice.all(func(d): return not d.visible), "nothing under it")
	ok(not cup._glow.visible, "and no light that gives away there's something to see")
	var where := cup.dice.map(func(d): return d.position)
	cup.put([1, 6, 0, 3])
	eq(cup.dice.map(func(d): return d.up()), [1, 6, 0, 3])
	eq(cup.dice.map(func(d): return d.position), where, "they lie where they lay")
	ok(cup._glow.visible, "light for whoever looks")
	cup.put([5, 5], 6)
	eq(cup.dice.map(func(d): return d.up()), [5, 5], "fewer dice")
	cup.free()


## Wherever they've landed: no part of any top is behind the cup, from where the camera is.
func test_you_see_all_your_dice_when_you_peek() -> void:
	var cup := Cup.new()
	cup.build(ProjectSettings.globalize_path("res://mod"))
	cup.put([1, 2, 3, 4, 5], 0)
	cup.peeked = 1.0
	var leather: MeshInstance3D = cup._leather.get_child(0)
	var walls: PackedVector3Array = leather.mesh.get_faces()
	var in_cup: Transform3D = (cup._leather.transform * leather.transform).affine_inverse()
	var eye: Vector3 = in_cup * (Transform3D(Cups.OWNER.scaled(Vector3.ONE * Cups.SIZE), Cups.PLACE).affine_inverse() * Cups.CAMERA_LOOK[1])
	var hidden := 0
	for s in 12:
		for lie in Cup.scatter(5, s):
			for corner in 4:
				var at: Vector2 = lie[0] + (Vector2.ONE * Die.EDGE / 2).rotated(lie[1] + corner * PI / 2)
				var from := in_cup * Vector3(at.x, Die.EDGE, at.y)
				for t in range(0, walls.size(), 3):
					if Geometry3D.segment_intersects_triangle(from, eye, walls[t], walls[t + 1], walls[t + 2]) != null:
						hidden += 1
						break
	eq(hidden, 0, "corners you can't see")
	cup.free()


## Every corner of the revolver, in its own space.
func _corners_of_the_gun() -> PackedVector3Array:
	var out := PackedVector3Array()
	for part in Model.load_parts(ProjectSettings.globalize_path("res://mod").path_join(TableGun.MODEL)).values():
		for i in part[0].get_surface_count():
			for point in part[0].surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				out.append(part[1] + point)
	return out


## The gun turns to whoever pays with everyone's cup and dice around it.
func test_the_gun_turns_clear_of_the_cups() -> void:
	var laid := Poses.of([0.0] + TableGun.LAID)
	var reach := 0.0
	for point in _corners_of_the_gun():
		var at: Vector3 = laid * point
		reach = maxf(reach, Vector2(at.y, at.z).length())
	var cup := Cup.new()
	cup.build(ProjectSettings.globalize_path("res://mod"))
	var place := Transform3D(Cups.OWNER.scaled(Vector3.ONE * Cups.SIZE), Cups.PLACE)
	var leather: MeshInstance3D = cup._leather.get_child(0)
	var nearest := {}
	for pose in {"over the dice": cup._leather.transform, "next to them": cup._lying(0.0), "rolling": cup._lying(-0.5)}.values():
		for point in leather.mesh.get_faces():
			var at: Vector3 = place * pose * leather.transform * point
			nearest[pose] = minf(nearest.get(pose, INF), Vector2(at.x, at.z).length())
	for pose in nearest:
		ok(reach > 2.0 and nearest[pose] > reach + 0.3, "it reaches %.2f, and there's a cup at %.2f" % [reach, nearest[pose]])
	cup.free()


## Whoever pays takes it from between them, and puts it back: over the cup next to their own dice, and anybody else's.
func test_the_gun_goes_over_the_cups() -> void:
	var cup := Cup.new()
	var cups := []
	for seat in 4:
		cups.append((Transform3D(Basis(Vector3.UP, TAU / 4 * seat)) * Transform3D(Cups.OWNER.scaled(Vector3.ONE * Cups.SIZE), Cups.PLACE) * cup._lying(0.0)).affine_inverse())
	cup.free()
	var corners := _corners_of_the_gun()
	for first_person in [true, false]:
		for what in ["pick up", "drop", "shoot"]:
			var keys := Held.way(what, first_person)
			var nearest := INF
			for i in 40:
				var gun := Poses.at(keys, lerpf(keys[-2][0], keys[-1][0], i / 39.0))
				for k in range(0, corners.size(), 5): # there are thousands
					for c in cups:
						var at: Vector3 = c * (gun * corners[k])
						nearest = minf(nearest, maxf(Vector2(at.x, at.z).length() - Cup.RIM, absf(at.y) - Cup.HEIGHT / 2) * Cups.SIZE)
			ok(nearest > 0.5, "%s in %s person: %.2f from a cup, and there's a hand around it" % [what, "first" if first_person else "third", nearest])


## The revolver hides the shotgun by taking it off every layer. The cups are lit like it, so they want the ones it had.
func test_what_lights_a_gun_thats_hidden() -> void:
	var looks := Looks.new()
	var gun := MeshInstance3D.new()
	gun.layers = 6
	eq(looks.layers_of(gun), 6)
	looks.hide_mesh(gun)
	eq(gun.layers, 0, "nobody sees it")
	eq(looks.layers_of(gun), 6, "but what's next to it is lit the same")
	looks._restore()
	eq([gun.layers, looks.layers_of(gun)], [6, 6])
	gun.free()
	looks.free()


## The sizes in the code are the model's.
func test_the_model_is_the_size_it_should_be() -> void:
	var cup := Cup.new()
	cup.build(ProjectSettings.globalize_path("res://mod"))
	var die: AABB = cup._mesh.get_aabb()
	ok(die.get_longest_axis_size() <= Die.EDGE + 0.01 and die.get_shortest_axis_size() >= Die.EDGE - 0.01, "a die: %s" % die.size)
	var leather: AABB = cup._leather.get_child(0).mesh.get_aabb()
	near(leather.position.y, 0.0, "its mouth is on the table", 0.01)
	near(leather.end.y, Cup.HEIGHT, "as high", 0.06)
	near(leather.size.x / 2, Cup.RIM, "as wide", 0.08)
	cup.free()


## Western dice: around the corner they share, the one, two and three go anticlockwise.
func test_its_the_right_way_round() -> void:
	eq(Die.FACES[1].cross(Die.FACES[2]), Die.FACES[3])


func test_the_turn_is_around_the_vertical() -> void:
	var from := Die.way_up(3, 0.0) * Die.FACES[1]
	var to := Die.way_up(3, 0.7) * Die.FACES[1]
	near(from.y, to.y, "as high as it was")
	near(from.signed_angle_to(to, Vector3.UP), 0.7)


func test_an_unknown_value_shows_nothing() -> void:
	var die := Die.new()
	die.put(0, 1.0)
	ok(not die.visible, "nothing to see")
	eq(die.up(), 0)
	die.put(4, 1.0)
	ok(die.visible, "there it is")
	eq(die.up(), 4)
	die.free()


func test_dice_under_a_cup_never_touch() -> void:
	var nearest := INF
	var furthest := 0.0
	for count in range(1, 6):
		for seed in SEEDS:
			var lies := Cup.scatter(count, seed)
			eq(lies.size(), count)
			var squares := []
			for l in lies:
				squares.append(_corners(l[0], l[1]))
			for i in count:
				for c in squares[i]:
					furthest = maxf(furthest, c.length())
				for j in i:
					nearest = minf(nearest, _distance(squares[i], squares[j]))
	ok(nearest >= Cup.GAP - 0.0001, "%.4f between the nearest two" % nearest)
	ok(furthest <= Cup.ROOM - Cup.GAP + 0.0001, "%.4f from the middle at most" % furthest)


func test_a_seed_always_lies_the_same_way() -> void:
	eq(Cup.scatter(5, 77), Cup.scatter(5, 77))
	ok(Cup.scatter(5, 77) != Cup.scatter(5, 78), "and another one doesn't")


## Sometimes one lies in the middle, sometimes they leave it open, and they're turned every way.
func test_they_lie_scattered() -> void:
	var middle := 0
	var quarters := {}
	for seed in SEEDS:
		var lies := Cup.scatter(5, seed)
		if lies.any(func(l): return l[0].length() < 0.3):
			middle += 1
		quarters[posmod(floori(lies[0][1] / (PI / 2)), 4)] = true
	ok(middle > SEEDS / 5 and middle < SEEDS * 4 / 5, "one near the middle in %d of %d" % [middle, SEEDS])
	eq(quarters.size(), 4)


static func _corners(at: Vector2, turned: float) -> Array:
	var out := []
	for k in 4:
		out.append(at + (Vector2.ONE * Die.EDGE / 2).rotated(turned + k * PI / 2))
	return out


## Between two squares that don't overlap; 0 if they do.
static func _distance(a: Array, b: Array) -> float:
	var nearest := INF
	for i in 4:
		for j in 4:
			var pair := Geometry2D.get_closest_points_between_segments(a[i], a[(i + 1) % 4], b[j], b[(j + 1) % 4])
			nearest = minf(nearest, pair[0].distance_to(pair[1]))
	var inside := Geometry2D.is_point_in_polygon(a[0], PackedVector2Array(b)) or Geometry2D.is_point_in_polygon(b[0], PackedVector2Array(a))
	return 0.0 if inside else nearest
