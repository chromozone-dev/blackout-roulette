## The items of Liar's Dice (modes/liars_dice/items) being used: what's seen by whom, how long it takes, and that nothing
## goes through anything else. Silent: the game's sounds aren't here.
extends "test_case.gd"

const Catalog = preload("res://mod/modes/liars_dice/items/catalog.gd")
const Cup = preload("res://mod/modes/liars_dice/table/cup.gd")
const Die = preload("res://mod/modes/liars_dice/table/die.gd")
const Pliers = preload("res://mod/modes/liars_dice/items/pliers.gd")
const Foot = preload("res://mod/modes/liars_dice/items/rabbits_foot.gd")
const Peephole = preload("res://mod/modes/liars_dice/items/peephole.gd")

const KEYS := ["peephole", "rabbits_foot", "pliers"]
const FAST := 2.0 # any faster and every wait() loses a lot of time to the end of its frame
const WAITS := 30 # an act has fewer, each up to a frame too long


func _act(key: String) -> Node3D:
	var act = load("res://mod/modes/liars_dice/items/%s.gd" % key).new()
	var folder := ProjectSettings.globalize_path("res://mod")
	ok(act.build(folder), "%s: the model loads" % key)
	act.cup = Cup.new()
	act.add_child(act.cup)
	act.cup.build(folder)
	act.from = Vector3(0, 0, -7) if key != "rabbits_foot" else Vector3(0, 0, 7) # that one's for your own
	tree().root.add_child(act)
	return act


## Uses all three at the same time, each with its result number `which`, and calls `check` with each every frame until they're
## over. Returns {key: its act}, for you to free. They have to take as long as they say: the others wait for that.
func _play_all(which: int, check: Callable) -> Dictionary:
	Engine.time_scale = FAST
	var acts := {}
	var took := {}
	for key in KEYS:
		var act = _act(key)
		acts[key] = act
		act.cup.put([0, 0, 0, 0, 0], 3)
		act.prepare(act.results()[which])
		(func():
			await act.use(act.results()[which])
			took[key] = true).call()
	var now := 0.0
	var frames_so_far := 0
	var ends := {}
	while ends.size() < acts.size() and now < 12.0:
		for key in acts:
			if took.has(key) and not ends.has(key):
				ends[key] = now
			elif not took.has(key):
				check.call(acts[key])
		await tree().process_frame
		now += acts.pliers.get_process_delta_time()
		frames_so_far += 1
	Engine.time_scale = 1.0
	var lost := WAITS * now / frames_so_far
	for key in acts:
		var says: float = acts[key].seconds()
		ok(ends.has(key) and ends[key] <= says + lost, "%s: %.2f s, not %.2f (and %.2f lost)" % [key, ends.get(key, INF), says, lost])
		if key != "rabbits_foot" or which == 0: # the others don't look under your cup
			ok(ends.get(key, 0.0) >= says - 0.6, "%s: only %.2f s, not %.2f" % [key, ends.get(key, 0.0), says])
	return acts


## What everyone who isn't meant to know anything gets to see: not one die in the cup, whatever is done with it.
func test_the_others_see_no_dice() -> void:
	var seen := [0]
	var acts: Dictionary = await _play_all(1, func(act):
		seen[0] += act.cup.dice.filter(func(d): return d.is_visible_in_tree()).size())
	eq(seen[0], 0, "dice seen")
	for key in acts:
		ok(not acts[key].prop.visible, "%s: it's gone again" % key)
		eq(acts[key].cup.body().transform.origin.snapped(Vector3.ONE * 0.001), Vector3(0, Cup.HEIGHT / 2, 0), "%s: the cup stands where it stood" % key)
		acts[key].free()


func test_who_uses_it_sees_what_they_are_meant_to() -> void:
	var known := {}
	var most := {}
	var acts: Dictionary = await _play_all(0, func(act):
		var visible: Array = act.cup.dice.filter(func(d): return d.is_visible_in_tree()).map(func(d): return d.up())
		most[act] = maxi(most.get(act, 0), visible.size())
		for v in visible:
			known[act] = known.get(act, {})
			known[act][v] = true)
	eq([most[acts.peephole], known.get(acts.peephole, {}).keys()], [1, [5]], "one die, and it's the one the host said")
	eq(acts.peephole.cup.values, [0, 0, 0, 0, 0], "and it's forgotten again")
	eq(most[acts.rabbits_foot], 5, "all of your own")
	eq(acts.rabbits_foot.cup.values, acts.rabbits_foot.results()[0].dice)
	eq(most[acts.pliers], 0, "they took one out, but that's all they know")
	eq(acts.pliers.cup.values.size(), 4)
	for key in acts:
		acts[key].free()


## Whose cup it is has their own dice in it, and still does when someone's had a look.
func test_looking_in_leaves_the_dice_alone() -> void:
	Engine.time_scale = 4 * FAST
	var act = _act("peephole")
	act.cup.put([1, 2, 3, 4, 5], 3)
	await act.use({"mine": false, "value": 0, "dice": []})
	eq(act.cup.dice.map(func(d): return d.up()), [1, 2, 3, 4, 5])
	act.free()
	Engine.time_scale = 1.0


## Whose cup it is knows which four are left.
func test_the_pliers_leave_the_other_four() -> void:
	Engine.time_scale = 4 * FAST
	var act = _act("pliers")
	act.cup.put([1, 2, 3, 4, 5], 3)
	await act.use({"mine": false, "dice": [1, 2, 4, 5]})
	eq(act.cup.dice.map(func(d): return d.up()), [1, 2, 4, 5])
	act.free()
	Engine.time_scale = 1.0


## What's left of the die ends up on the table around the cup, where the cup can still move.
func test_the_pieces_come_to_lie_beside_the_cup() -> void:
	var act = _act("pliers")
	act.prop.transform = act.there(Vector3(0.3, 3.4, 0.7), Vector3(0.32, 0.5, 0.35))
	act.set_process(false)
	for n in 12:
		act._crush()
		eq(act._loose.size(), Pliers.SHARDS.size() + Pliers.CRUMBS)
		for i in 60 * 4:
			act._process(1.0 / 60.0)
		for bit in act._loose:
			var m: MeshInstance3D = bit.node
			var out := Vector2(m.position.x, m.position.z).length()
			ok(bit.hits == 3, "it lies still")
			near(m.position.y, Pliers.low_of(m), "on the table", 0.001)
			ok(out > Cup.RIM + 0.2 and out <= Pliers.FAR + 0.001, "beside the cup: %.2f" % out)
		act.tidy()
	act.free()


## The jaws go around a die without going into it: their teeth touch it, no more.
func test_the_pliers_hold_a_die() -> void:
	var act = _act("pliers")
	act._open(Pliers.HOLDS)
	var deepest := 0.0
	var half := Die.EDGE / 2
	for jaw in [act._left, act._right]:
		for v in jaw.mesh.get_faces():
			var at: Vector3 = (jaw.transform * v - Pliers.GRIP).abs()
			if at.y < half and at.z < half:
				deepest = maxf(deepest, half - at.x)
	ok(deepest < 0.035, "how far the teeth go in: %.3f" % deepest)
	ok(deepest > -0.01, "but they touch it: %.3f" % deepest)
	act.free()


## Rubbing, the foot touches the leather and doesn't sink into it, and its chain stays outside as well.
func test_the_foot_stays_out_of_the_cup() -> void:
	var act = _act("rabbits_foot")
	var points: PackedVector3Array = act.parts.foot[0].get_faces()
	var walls: PackedVector3Array = act.cup.body().get_child(0).mesh.get_faces()
	var end := INF # how low the closed end of the cup is, in its middle
	for v in walls:
		if Vector2(v.x, v.z).length() < 0.05 and v.y > 2.2:
			end = minf(end, v.y)
	var lowest := INF
	for i in 24:
		var pose: Array = Foot._rubbing(i / 24.0)
		var at := Transform3D(Basis.from_euler(pose[1]), pose[0])
		for v in points:
			var p := at * v
			var out := Vector2(p.x, p.z).length()
			if out < 0.98:
				var floor_here := end if out < 0.8 else Cup.HEIGHT
				lowest = minf(lowest, p.y - floor_here)
	ok(lowest > -0.03 and lowest < 0.05, "between the foot and the leather: %.3f" % lowest)
	act.prop.show()
	act.prop.transform = Transform3D(Basis.from_euler(Foot._rubbing(0.0)[1]), Foot._rubbing(0.0)[0])
	act._hang()
	act.set_process(false)
	for i in 240:
		var pose: Array = Foot._rubbing(fmod(i / 26.0, 1.0))
		act.prop.transform = Transform3D(Basis.from_euler(pose[1]), pose[0])
		act._process(1.0 / 60.0)
		for b in act._balls:
			ok(b.position.y >= Cup.HEIGHT or Vector2(b.position.x, b.position.z).length() > Foot.wall(b.position.y), "the chain is outside")
	act.free()


## As the game lays them out: on the table, not in it, and no bigger than the place for one.
func test_they_stand_on_the_table() -> void:
	eq(Catalog.CATALOG.map(func(item): return item.key), KEYS)
	for key in KEYS:
		var act = _act(key)
		var root: Node3D = act.standing()
		var box := AABB()
		var first := true
		for m in root.get_children():
			for v in m.mesh.get_faces():
				var at: Vector3 = m.transform * v
				box = AABB(at, Vector3.ZERO) if first else box.expand(at)
				first = false
		near(box.position.y, 0.0, "%s: its lowest point" % key, 0.02)
		ok(box.size.x < 1.65 and box.size.z < 1.65 and box.size.y < 2.0, "%s: %s" % [key, box.size])
		ok(Vector2(box.get_center().x, box.get_center().z).length() < 0.2, "%s: in the middle of its place: %s" % [key, box.get_center()])
		root.free()
		act.free()
