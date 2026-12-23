## A leather cup and the dice in it: how they move and what that sounds like. It knows what the dice show,
## but decides nothing: whoever uses it says what they are. A 0 is a die whose value nobody here knows: it's
## heard, but never seen.
##
## The origin is on the table, in the middle of where the cup stands. Its owner sits at +Z.
## assets/src/dice_model.py makes the model; the sizes here are the same.
##
## Every move returns when it's done. One at a time.
extends Node3D

signal slammed # it hit the table

const Model = preload("../../../sdk/fx/model.gd")
const Die = preload("die.gd")
const Sounds = preload("dice_sounds.gd")

const MODEL := "assets/dice.glb"
const HEIGHT := 2.4
const RIM := 1.12                       # from the middle to the outside of its rim
const ROOM := 0.92                      # and to the leather inside, as high as a die
const GAP := 0.03                       # between two dice at least, and between a die and the leather

const PEEK_ANGLE := deg_to_rad(52)      # its owner sees every die, wherever it lies (tested): at 44 they just do
const HELD := Vector3(0, 2.5, 0.25)     # where its middle is while it's shaken, mouth up
const MOUTH_UP := -PI                   # around X. On the way there and back the mouth passes its owner.
const JIGGLES := 60

## Seconds.
const RAISE := 0.3
const DROP := 0.17
const PEEK := 0.3
const LOWER := 0.17

var values: Array = []                  # what each die shows, 0 if nobody here knows
var dice: Array[Die] = []
var sounds := Sounds.new()
var aside := Vector3(2.4, 0, 0.2)       # where it lies after a reveal: on its owner's right, next to the dice

var layers := 1:                        # what light falls on it
	set(v):
		layers = v
		for m in find_children("*", "MeshInstance3D", true, false):
			m.layers = v

var peeked := 0.0:                      # 0 flat on the table, 1 the near rim is up
	set(v):
		peeked = v
		_pose_peek()

var _leather := Node3D.new()            # around the cup's middle
var _loose := Node3D.new()              # the dice: on the table, or along with the cup
var _glow := OmniLight3D.new()
var _mesh: Mesh
var _lies: Array = []                   # scatter()
var _off := false                       # the cup is next to the dice, not over them
var _tip: Tween                         # peek() or lower(), whichever was last


## False if the model can't be loaded. `folder`: the mod's.
func build(folder: String) -> bool:
	var parts := Model.load_parts(folder.path_join(MODEL))
	if not parts.has_all(["cup", "die"]):
		return false
	add_child(_leather)
	var m := MeshInstance3D.new()
	m.mesh = parts.cup[0]
	m.position.y = -HEIGHT / 2
	_leather.add_child(m)
	_mesh = parts.die[0]
	add_child(_loose)
	# It's dark under there. This is only for whoever sees the dice, and only while they look.
	_glow.omni_range = 1.7
	_glow.light_energy = 0.0
	_glow.light_color = Color(1.0, 0.88, 0.72)
	_glow.position = Vector3(0, 1.05, 0.35)
	add_child(_glow)
	sounds.setup(folder.path_join("assets"))
	peeked = 0.0
	return true


## The cup itself: its origin is in the middle of it, its closed end is up (+Y), its owner is at +Z.
func body() -> Node3D:
	return _leather


# --- What's in it ---------------------------------------------------------------------------------------

## What the dice show. `seed` is how they lie: the same one lies the same way everywhere, and says nothing about
## the values. Without one they stay where they are, to fill in the values later (for a reveal, say).
func put(new_values: Array, seed := -1) -> void:
	values = new_values.duplicate()
	while dice.size() > values.size():
		dice.pop_back().queue_free()
	while dice.size() < values.size():
		var d := Die.new()
		d.build(_mesh)
		d.get_child(0).layers = layers
		_loose.add_child(d)
		dice.append(d)
	if seed >= 0 or _lies.size() != values.size():
		_lies = scatter(values.size(), maxi(seed, 0))
	if not _in_cup():
		_lay_down()
		_pose_peek() # its light is only for those who see them


## Dice on the table under a cup: [[from its middle (x, z), turned by], ...]. They touch neither each other nor
## the leather. They start in a ring or a cross, where there's room for five, and get jostled: too tight for one
## to become the other.
static func scatter(count: int, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := []
	var first := rng.randf() * TAU
	var cross := rng.randf() < 0.5
	for i in count:
		var a := first + (TAU / 4 * i if cross else TAU / count * i)
		out.append([Vector2(0.0 if cross and i == 4 else 0.605, 0).rotated(a), a])
	for n in JIGGLES * count:
		var i := n % count
		var was: Array = out[i]
		out[i] = [was[0] + Vector2(rng.randf_range(0.0, 0.3), 0).rotated(rng.randf() * TAU), was[1] + rng.randf_range(-0.7, 0.7)]
		if not _fits(out, i):
			out[i] = was
	for lie in out: # any side can be in front
		lie[1] += PI / 2 * rng.randi_range(0, 3)
	return out


static func _fits(lies: Array, i: int) -> bool:
	var at: Vector2 = lies[i][0]
	var turned: float = lies[i][1]
	var corner := at.rotated(-turned).abs() + Vector2.ONE * Die.EDGE / 2
	if corner.length() > ROOM - GAP:
		return false
	for j in lies.size():
		if j != i and not _apart(at - lies[j][0], turned, lies[j][1]):
			return false
	return true


## Two squares are apart if they are along one of their own sides.
static func _apart(between: Vector2, a: float, b: float) -> bool:
	var reach := Die.EDGE / 2 * (1.0 + absf(cos(a - b)) + absf(sin(a - b))) + GAP
	for turned in [a, b]:
		var d := between.rotated(-turned).abs()
		if maxf(d.x, d.y) >= reach:
			return true
	return false


func _lay_down() -> void:
	for i in dice.size():
		dice[i].position = Vector3(_lies[i][0].x, Die.EDGE / 2, _lies[i][0].y)
		dice[i].put(values[i], -_lies[i][1]) # Godot turns the other way around Y than from x to z


## On the table, with the dice under it.
func is_down() -> bool:
	return not _off and not _in_cup()


func _in_cup() -> bool:
	return _loose.get_parent() == _leather


func _known() -> bool:
	return values.any(func(v): return v != 0)


# --- Poses --------------------------------------------------------------------------------------------------

## Tipped over the far edge of its rim, which stays where it is.
func _pose_peek() -> void:
	if _off or _in_cup():
		return
	var edge := Vector3(0, 0, -RIM)
	var tipped := Basis(Vector3.RIGHT, -peeked * PEEK_ANGLE)
	_leather.transform = Transform3D(tipped, edge + tipped * (Vector3(0, HEIGHT / 2, 0) - edge))
	_glow.light_energy = 0.8 * peeked if _known() else 0.0
	_glow.visible = _glow.light_energy > 0.0


## Lying on its side, its mouth to the dice, rolled a bit further by `roll`.
func _lying(roll: float) -> Transform3D:
	var slope := atan2(RIM - 0.86, HEIGHT) # it's narrower at the closed end
	var b := Basis(Vector3.UP, -0.35) * Basis(Vector3.BACK, -PI / 2 - slope) * Basis(Vector3.UP, -0.75 + roll)
	return Transform3D(b, Vector3(aside.x, aside.y + (RIM + 0.86) / 2, aside.z + 0.45 * roll))


func _tween_to(to: Transform3D, seconds: float, trans := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT, high := 0.0) -> Tween:
	var from := _leather.transform
	var tw := create_tween()
	tw.tween_method(func(t: float):
		_leather.transform = from.interpolate_with(to, t)
		_leather.position.y += high * 4.0 * t * (1.0 - t), 0.0, 1.0, seconds).set_trans(trans).set_ease(ease)
	return tw


# --- Moves: each returns when it's done -------------------------------------------------------------------------

## Picks it all up, mouth up, and shakes it for about this long. It's still in the air afterwards: slam() is next.
func shake(seconds := 1.3) -> void:
	if _off:
		await _gather()
	else:
		await _pick_up()
	var left := seconds
	var side := 1.0 if randf() < 0.5 else -1.0
	while left > 0.0: # every jerk is its own: how far, how long, how many dice hit at once
		var hard := randf_range(0.6, 1.0)
		var takes := randf_range(0.1, 0.17)
		var to := _held(Vector3(side * 0.42 * hard, randf_range(-0.25, 0.3), randf_range(-0.15, 0.15)), Vector3(randf_range(-0.2, 0.15), 0, -side * 0.3 * hard))
		_tumble(takes)
		await _tween_to(to, takes, Tween.TRANS_QUAD).finished
		if not dice.is_empty():
			sounds.rattle(self, randi_range(mini(2, dice.size()), dice.size()), lerpf(-6.0, 0.0, hard))
		left -= takes
		side = -side


func _held(off := Vector3.ZERO, tilt := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(tilt) * Basis(Vector3.RIGHT, MOUTH_UP), HELD + off)


## From the table, scooping up what was under it.
func _pick_up() -> void:
	if peeked > 0.0:
		await lower()
	_stop_tipping()
	sounds.play(self, "lift")
	_into_cup()
	await _turn_over(0.0, MOUTH_UP, Vector3(0, HEIGHT / 2, 0), HELD, RAISE).finished
	_leather.transform = _held()


func _turn_over(from_angle: float, to_angle: float, from: Vector3, to: Vector3, seconds: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(func(t: float):
		_leather.transform = Transform3D(Basis(Vector3.RIGHT, lerpf(from_angle, to_angle, smoothstep(0.0, 1.0, t))), from.lerp(to, t)), 0.0, 1.0, seconds)
	return tw


func _into_cup() -> void:
	_loose.reparent(_leather, false)
	for d in dice:
		d.position = _somewhere_inside()


## Near the closed end, or on its way to the mouth. In the cup's own space, where that's up.
func _somewhere_inside() -> Vector3:
	var a := randf() * TAU
	return Vector3(0.36 * cos(a), HEIGHT / 2 - 0.45 - 0.9 * randf() * randf(), 0.36 * sin(a))


func _tumble(seconds: float) -> void:
	for d in dice:
		var tw := create_tween().set_parallel()
		tw.tween_property(d, "position", _somewhere_inside(), seconds)
		tw.tween_property(d, "quaternion", Quaternion.from_euler(Vector3(randf(), randf(), randf()) * TAU), seconds)


## After a reveal: the cup turns its mouth up behind the dice and they go in one by one.
func _gather() -> void:
	sounds.play(self, "lift", -4.0)
	var ready := Transform3D(Basis(Vector3.RIGHT, MOUTH_UP + 0.35), Vector3(0.0, 2.0, 1.7))
	await _tween_to(ready, 0.3, Tween.TRANS_SINE, Tween.EASE_IN_OUT, 0.3).finished
	for d in dice:
		var from := d.position
		var spin := Vector3(randf_range(5, 9), randf_range(-4, 4), 0)
		var turned := d.rotation
		var tw := create_tween()
		tw.tween_method(func(t: float):
			d.position = from.lerp(ready.origin + Vector3(0, 0.5, 0), t) + Vector3(0, 1.8 * t * (1.0 - t) * 2.0, 0)
			d.rotation = turned + spin * t, 0.0, 1.0, 0.2)
		tw.tween_callback(func():
			d.hide()
			sounds.drop_in(self))
		await get_tree().create_timer(randf_range(0.07, 0.11), false).timeout
	await get_tree().create_timer(0.18, false).timeout
	_off = false
	_into_cup()
	for i in dice.size():
		dice[i].visible = values[i] != 0
	await _tween_to(_held(), 0.16).finished


## Upside down onto the table, with the dice under it.
func slam() -> void:
	if not _in_cup():
		return
	await _tween_to(_held(Vector3(0, 0.45, 0.1), Vector3(-0.25, 0, 0)), 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT).finished
	var from := _leather.position
	var tw := create_tween()
	tw.tween_method(func(t: float):
		_leather.transform = Transform3D(Basis(Vector3.RIGHT, lerpf(MOUTH_UP - 0.25, 0.0, minf(1.0, t * 1.25))), from.lerp(Vector3(0, HEIGHT / 2, 0), t * t)), 0.0, 1.0, DROP)
	await tw.finished
	_loose.reparent(self, false)
	_lay_down()
	peeked = 0.0
	sounds.slam(self, dice.size())
	slammed.emit()
	# It jumps, tilted, and drops flat. Too low to see under.
	var tilt := randf_range(-0.03, 0.03)
	var hop := create_tween()
	hop.tween_method(func(t: float):
		var up := 4.0 * t * (1.0 - t)
		_leather.transform = Transform3D(Basis(Vector3.BACK, tilt * up) * Basis(Vector3.UP, 0.05 * tilt * t), Vector3(0, HEIGHT / 2 + 0.045 * up, 0)), 0.0, 1.0, 0.11)
	await hop.finished
	peeked = 0.0
	if not dice.is_empty():
		sounds.settle(self)


## Its owner looks: the near rim comes up, and stays there until lower(). One can cut the other short.
func peek() -> void:
	if _off or _in_cup():
		return
	sounds.play(self, "scrape")
	await _tip_to(1.0, PEEK, Tween.TRANS_BACK, Tween.EASE_OUT)


func lower() -> void:
	if peeked == 0.0:
		return
	sounds.play(self, "lower")
	await _tip_to(0.0, LOWER, Tween.TRANS_QUAD, Tween.EASE_IN)


func _tip_to(how_far: float, seconds: float, trans: Tween.TransitionType, ease: Tween.EaseType) -> void:
	_stop_tipping()
	_tip = create_tween()
	_tip.tween_property(self, "peeked", how_far, seconds).set_trans(trans).set_ease(ease)
	await get_tree().create_timer(seconds, false).timeout # not the tween: it never finishes if it's cut short


func _stop_tipping() -> void:
	if _tip != null:
		_tip.kill()


## This one counts: it hops, and stays bigger than the others.
func point_out(i: int) -> void:
	sounds.set_down(self)
	dice[i].count_it()


## Off it comes, for everyone to see. The dice stay where they are, the cup lies down next to them.
## put() the values first if they weren't known here.
func reveal() -> void:
	if _off or _in_cup():
		return
	sounds.play(self, "lift")
	_stop_tipping()
	_off = true
	peeked = 0.0
	_glow.hide()
	var up := Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, HEIGHT / 2 + 1.2, 0.1))
	await _tween_to(up, 0.2, Tween.TRANS_QUAD, Tween.EASE_OUT).finished
	await _tween_to(_lying(-0.5), 0.32, Tween.TRANS_SINE, Tween.EASE_IN, 0.35).finished
	sounds.play(self, "aside")
	var tw := create_tween() # it rolls until it finds its balance
	tw.tween_method(func(r: float): _leather.transform = _lying(r), -0.5, 0.12, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(r: float): _leather.transform = _lying(r), 0.12, 0.0, 0.25).set_trans(Tween.TRANS_SINE)
	await tw.finished
