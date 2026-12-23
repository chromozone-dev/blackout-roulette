extends "res://tests/test_case.gd"

const Penny = preload("res://mod/modes/russian_roulette/items/bad_penny.gd")
const Model = preload("res://mod/sdk/fx/model.gd")

const SEATS := [Vector3(0, 1, 4), Vector3(4, 1, 0), Vector3(-4, 1.4, 0), Vector3(0.3, 0.8, -4), Vector3(2, 1, 3)]
const STEP := 1.0 / 240.0


## Every moment of a flip, from FROM to TO: calls `check` with the time and where the coin is.
func _through(from: Vector3, heads: bool, check: Callable) -> void:
	for i in int(Penny.END / STEP) + 1:
		check.call(i * STEP, Penny.pose(i * STEP, from, heads))


func test_it_lies_flat_on_the_side_it_was_told() -> void:
	for from in SEATS:
		for heads in [true, false]:
			for t in [Penny.FLAT, 3.0, Penny.END]:
				var at: Transform3D = Penny.pose(t, from, heads)
				near(at.basis.y.y, 1.0 if heads else -1.0, "which side is up")
				near(at.origin.y, Penny.HALF, "on the table")
				near(Vector2(at.origin.x, at.origin.z).length(), 0.0, "in the middle")


func test_it_lies_there_long_enough_to_read() -> void:
	ok(Penny.END - Penny.FLAT >= 1.0, "at least a second")
	ok(Penny.END <= 3.7, "but it's soon over")


## Heads has its top at -Z of the coin; on tails it's at +Z, like a real coin turned over forwards.
func test_the_viewer_sees_it_the_right_way_up() -> void:
	for heads in [true, false]:
		var top: Vector3 = Penny.pose(Penny.END, SEATS[0], heads).basis * (Vector3.FORWARD if heads else Vector3.BACK)
		ok(top.z < -0.95, "its top is away from the viewer (heads %s: %s)" % [heads, top])


## The sizes are written down twice: here and in bad_penny_model.py.
func test_the_model_is_as_big_as_it_thinks() -> void:
	var parts := Model.load_parts(ProjectSettings.globalize_path("res://mod/assets/bad_penny.glb"))
	ok(parts.has("coin") and parts.has("stack"), "both parts are there")
	if not parts.has("coin"):
		return
	var box: AABB = parts.coin[0].get_aabb()
	var far := Vector3(maxf(-box.position.x, box.end.x), maxf(-box.position.y, box.end.y), maxf(-box.position.z, box.end.z))
	ok(far.x <= Penny.R + 0.0005 and far.z <= Penny.R + 0.0005 and far.y <= Penny.HALF + 0.0005, "it stays inside: %s" % far)
	near(far.y, Penny.HALF, "and it's as thick", 0.005)
	near(far.x, Penny.R, "and as wide", 0.03)


func test_it_never_goes_into_the_table() -> void:
	for from in SEATS:
		for heads in [true, false]:
			var lowest := [INF, 0.0]
			_through(from, heads, func(t: float, at: Transform3D):
				# The lowest point of a cylinder, from the coin's own sides.
				var low := INF
				for k in 64:
					for side in [-1.0, 1.0]:
						low = minf(low, (at * Vector3(cos(TAU * k / 64) * Penny.R, side * Penny.HALF, sin(TAU * k / 64) * Penny.R)).y)
				if low < lowest[0]:
					lowest[0] = low
					lowest[1] = t)
			ok(lowest[0] > -0.0005, "from %s, heads %s: %.4f at %.2f s" % [from, heads, lowest[0], lowest[1]])


## Once it's on its edge it stays on the table, but for the little hop.
func test_it_doesnt_float() -> void:
	for heads in [true, false]:
		_through(SEATS[0], heads, func(t: float, at: Transform3D):
			if t > Penny.LAND + Penny.HOP_TIME:
				near(at.origin.y, Penny.clearance(at.basis.y.y), "touching at %.2f s" % t, 0.001))


func test_nothing_gives_it_away_before_it_falls() -> void:
	for from in SEATS:
		var i := 0
		while i * STEP <= Penny.FALL:
			var a: Transform3D = Penny.pose(i * STEP, from, true)
			ok(a.is_equal_approx(Penny.pose(i * STEP, from, false)), "the same at %.2f s" % (i * STEP))
			i += 1
		var upright: Transform3D = Penny.pose(Penny.FALL, from, true)
		near(upright.basis.y.y, 0.0, "dead upright as it goes")
		ok(absf(upright.basis.y.z) < 0.25, "and its edge to the viewer")


## Both ways are each other's mirror image: neither is quicker or louder.
func test_it_falls_the_same_either_way() -> void:
	for k in 20:
		var t := lerpf(Penny.FALL, Penny.FLAT, k / 19.0)
		near(Penny.pose(t, SEATS[0], true).basis.y.y, -Penny.pose(t, SEATS[0], false).basis.y.y, "at %.2f s" % t)


func test_it_shows_both_sides_while_it_sways() -> void:
	var seen := {}
	var most := 0.0
	_through(SEATS[0], true, func(t: float, at: Transform3D):
		if t > Penny.LAND and t < Penny.FALL and absf(at.basis.y.y) > 0.2:
			seen[at.basis.y.y > 0.0] = true
		if t > Penny.LAND and t < Penny.FALL:
			most = maxf(most, absf(at.basis.y.y)))
	eq(seen.size(), 2, "it leans both ways")


func test_it_moves_without_jumps() -> void:
	for from in SEATS:
		for heads in [true, false]:
			var last := [Penny.pose(0.0, from, heads)]
			_through(from, heads, func(t: float, at: Transform3D):
				ok(last[0].origin.distance_to(at.origin) < 0.12, "at %.3f s it's %s, was %s" % [t, at.origin, last[0].origin])
				var turned := Quaternion(last[0].basis).angle_to(Quaternion(at.basis))
				ok(turned < 0.35, "at %.3f s it turned by %.2f" % [t, turned])
				last[0] = at)


func test_it_starts_where_its_flipped_from() -> void:
	for from in SEATS:
		ok(Penny.pose(0.0, from, true).origin.is_equal_approx(from), "from %s" % from)


func test_the_rattle_speeds_up() -> void:
	var times: Array = Penny.cues().map(func(c): return c[0])
	for i in range(1, times.size()):
		ok(times[i] >= times[i - 1], "in order")
	var ticks: Array = times.filter(func(t): return t > Penny.FALL and t < Penny.FLAT)
	ok(ticks.size() >= 6, "enough of them: %d" % ticks.size())
	for i in range(2, ticks.size()):
		ok(ticks[i] - ticks[i - 1] <= ticks[i - 1] - ticks[i - 2] + 0.005, "closer and closer")
