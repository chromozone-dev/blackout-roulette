## The Pliers: they go in under someone's cup, come out with a die, and crush it over that cup, where everyone
## sees it. From then on whoever's cup it is has one die less, and so has the table; only they can work out what it was.
## assets/src/pliers_model.py makes the model; the sizes here are the same.
##
## result: {mine, dice: what's still under the cup (only on the machine of whose it is)}. The die in the jaws has all six
## sides, like any die: which of them was up under there isn't something it can show, and it's turned at random.
extends "cup_act.gd"

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"

const SAW := I + "mp_pick up item id 1 handsaw.ogg"
const SAWN := I + "mp_place down item id 1 handsaw.ogg"

const GRIP := Vector3(0, 0, -0.62)      # between the jaws, from the bolt: the middle of the die
const HOLDS := deg_to_rad(23.5)         # how far each half is open around a die
const WIDE := deg_to_rad(31)
const PIECES := deg_to_rad(12)          # and around what's left of one
const SHARDS := ["shard1", "shard2", "shard3"]
const CRUMBS := 9

const TIP := deg_to_rad(17)             # how far the cup comes up for them
const UNDER := Vector3(0, 0.27, 0.62)   # where the die is they get hold of
const OUTSIDE := Vector3(0, 0.27, 2.0)
const OVER := Vector3(0, 3.35, 0.15)    # and where they crush it: high enough for whoever's cup it is, too
const BESIDE := Vector3(0, 2.5, 1.75)   # on the way there, clear of the leather
const AWAY := Vector3(2.6, 0.2, 7.2)
const LYING := 0.6                      # on the table they're smaller, or they wouldn't fit between the others

const FALLS := 34.0                     # how fast things fall, in the game's units
const BOUNCE := 0.3
const FAR := 1.72                       # no piece ends up further away from the cup's middle

var _left: Node3D
var _right: Node3D
var _die := Node3D.new()                # in the jaws, in one piece
var _loose := []                        # what's falling: {node, v, spin, hits, heard}


func model() -> String:
	return "pliers.glb"


##   in, away  steel in someone's hand                snap   the jaws bite at nothing
##   pry       under the rim, and it comes up         creak  the bone holds
##   crush     and gives, and the jaws meet           down   they land on the table
func sounds() -> Dictionary:
	return {
		"down": [[0.0, SAWN, 0.0, 0.35, 0.9, 2.0]],
		"in": [[0.0, A + "pick up metal.ogg", 0.16, 0.3, 1.0, 12.0], [0.0, SAW, 0.02, 0.24, 0.85, 8.0]],
		"snap": [[0.0, A + "place down handcuffs.ogg", 0.006, 0.05, 0.85, 11.0], [0.0, A + "briefcase latch1.ogg", 0.05, 0.05, 0.8, 4.0]],
		"pry": [[0.0, SAWN, 0.02, 0.13, 0.95, 4.0], [0.03, I + "mp_place down item id 4 cigarettes.ogg", 0.02, 0.2, 0.55, 3.0]],
		"creak": [[0.0, A + "crack1.ogg", 0.045, 0.16, 0.55, 1.0], [0.29, A + "crack3.ogg", 0.012, 0.11, 0.6, 2.0]],
		"crush": [[0.0, A + "crack6.ogg", 0.058, 0.13, 0.78, 4.0], [0.01, A + "crack5.ogg", 0.15, 0.05, 0.66, 4.0], [0.05, A + "crack2.ogg", 0.03, 0.05, 0.6, 4.0],
			[0.05, A + "shell latch2.ogg", 0.262, 0.14, 0.9, -5.0], [0.0, SAWN, 0.245, 0.06, 0.8, 4.0]],
		"away": [[0.0, SAW, 0.02, 0.3, 0.8, 9.0]],
	}


func seconds() -> float:
	return 4.2


func moments() -> Array:
	return [0.35, 1.15, 1.35, 1.75, 2.2, 2.95, 3.12, 3.6]


func results() -> Array:
	return [{"mine": true}, {"mine": false}]


func assemble() -> void:
	_left = add(prop, "left")
	_right = add(prop, "right")
	add(prop, "bolt")
	_die.position = GRIP
	prop.add_child(_die)
	for name in SHARDS:
		add(_die, name)
	_open(0.0)


## On the table, what's left of the last one still in their jaws. They rest on the bolt's nut and the ends of the handles.
func standing() -> Node3D:
	var root := Node3D.new()
	var turned := Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.054)
	var bolt := turned * Vector3(0, 0, -0.32) + Vector3(0, 0.23, 0)
	for part in ["left", "right", "bolt"]:
		var way: float = {"left": -PIECES, "right": PIECES}.get(part, 0.0)
		_lay(root, part, turned * Basis(Vector3.UP, way), bolt)
	_lay(root, "shard1", turned * Basis(Vector3.UP, 0.05) * Basis(Vector3.RIGHT, PI / 2 - 0.15), bolt + turned * Vector3(0.0, 0.05, -0.72))
	_lay(root, "shard3", Basis(Vector3.UP, 0.5), Vector3(0.12, 0, -1.02), true)
	_lay(root, "crumb", Basis(Vector3.UP, 1.5), Vector3(-0.3, 0, -1.3), true)
	_lay(root, "crumb", Basis(Vector3.UP, 0.4), Vector3(-0.86, 0, -0.35), true)
	return root


func _lay(root: Node3D, part: String, turned: Basis, at: Vector3, on_table := false) -> void:
	var m := add(root, part)
	m.transform = Transform3D(turned.scaled(Vector3.ONE * LYING), at * LYING)
	if on_table:
		m.position.y = low_of(m)


func _open(angle: float) -> void:
	_left.rotation.y = -angle
	_right.rotation.y = angle


func _jaws(from_angle: float, to_angle: float, in_seconds: float, trans := Tween.TRANS_QUAD, ease := Tween.EASE_IN_OUT) -> void:
	var tw := create_tween()
	tw.tween_method(_open, from_angle, to_angle, in_seconds).set_trans(trans).set_ease(ease)
	await tw.finished


func tidy() -> void:
	for bit in _loose:
		bit.node.queue_free()
	_loose.clear()


func use(result: Dictionary) -> void:
	var mine: bool = result.get("mine", false)
	tidy()
	_die.hide()
	_die.basis = Die.way_up(randi_range(1, 6), PI / 2 * randi_range(0, 3))
	_open(0.0)
	prop.transform = there(AWAY, Vector3(-0.3, 0.7, 0.0))
	prop.show()
	if mine:
		look.emit(Vector3(1.5, 3.3, 7.0), Vector3(0, 0.9, 0.9), FOV)
	sound("in")
	# In they come, with two bites at nothing.
	bring(prop, Vector3(0.5, 1.5, 3.3), Vector3(0.15, 0.35, -0.5), 0.4, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await wait(0.22)
	for i in 2:
		await _jaws(0.0, WIDE * 0.7, 0.09)
		await _jaws(WIDE * 0.7, 0.0, 0.05, Tween.TRANS_QUAD, Tween.EASE_IN)
		sound("snap", -3.0 * i, 1.0 + 0.06 * i)
	# Their tips under the rim, and up it goes.
	await bring(prop, _gripping(OUTSIDE, -0.06), Vector3(-0.06, 0, 0), 0.26)
	sound("pry")
	_tip_cup(0.0, TIP, 0.2)
	_jaws(0.0, WIDE, 0.2)
	await wait(0.06)
	await bring(prop, _gripping(UNDER, 0.02), Vector3(0.02, 0, 0), 0.2)
	await _jaws(WIDE, HOLDS, 0.1)
	cup.sounds.set_down(self)
	await wait(0.1)
	_die.show()
	var left: Array = result.get("dice", [])
	if left.is_empty():
		left.resize(maxi(cup.values.size() - 1, 0))
		left.fill(0)
	cup.put(left)
	await bring(prop, _gripping(OUTSIDE + Vector3(0, 0.1, 0.35), 0.0), Vector3.ZERO, 0.13, Tween.TRANS_QUAD, Tween.EASE_IN)
	_drop_cup()
	# Up over the cup, for everyone to see.
	if mine:
		look.emit(Vector3(0.5, 4.1, 7.0), Vector3(0, 2.6, 0.3), FOV)
	var turned := Vector3(0.32, 0.5, 0.35)
	await bring(prop, _gripping_turned(BESIDE, turned * 0.6), turned * 0.6, 0.24, Tween.TRANS_QUAD, Tween.EASE_IN)
	await bring(prop, _gripping_turned(OVER, turned), turned, 0.26, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await wait(0.22)
	sound("creak")
	await _squeeze(_gripping_turned(OVER, turned), turned)
	sound("crush")
	_crush()
	await _jaws(HOLDS, 0.0, 0.05, Tween.TRANS_QUAD, Tween.EASE_IN)
	await wait(0.75)
	if mine:
		looked.emit()
	sound("away")
	await bring(prop, AWAY, Vector3(-0.2, 0.8, 0.3), 0.45, Tween.TRANS_QUAD, Tween.EASE_IN)
	prop.hide()


## Where the bolt is when they hold something at `at`, pitched by `up`.
static func _gripping(at: Vector3, up: float) -> Vector3:
	return _gripping_turned(at, Vector3(up, 0, 0))


static func _gripping_turned(at: Vector3, turned: Vector3) -> Vector3:
	return at - Basis.from_euler(turned) * GRIP


## Bone is hard: they shake before it gives.
func _squeeze(at: Vector3, turned: Vector3) -> void:
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.028 * k
		prop.transform = there(at + off, turned + Vector3(0, 0, randf_range(-0.03, 0.03) * k))
		_open(HOLDS - 0.02 * k), 0.0, 1.0, 0.5)
	await tw.finished
	prop.transform = there(at, turned)


# --- The cup ----------------------------------------------------------------------------------------------------

## The near rim comes up, over the far one.
func _pose_cup(angle: float) -> void:
	var edge := side() * Vector3(0, 0, -Cup.RIM)
	var tipped := Basis(side().basis.x, -angle)
	cup.body().transform = Transform3D(tipped, edge + tipped * (Vector3(0, Cup.HEIGHT / 2, 0) - edge))


func _tip_cup(was: float, to: float, in_seconds: float) -> void:
	var tw := create_tween()
	tw.tween_method(_pose_cup, was, to, in_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _drop_cup() -> void:
	var tw := create_tween()
	tw.tween_method(_pose_cup, TIP, 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		cup.sounds.play(self, "thump")
		cup.sounds.settle(self))
	tw.tween_method(func(k: float): _pose_cup(0.03 * sin(k * PI)), 0.0, 1.0, 0.09)


# --- What's left of it --------------------------------------------------------------------------------------------

func _crush() -> void:
	_die.hide()
	var middle: Transform3D = prop.transform * _die.transform
	var first := randf() * TAU
	for i in SHARDS.size():
		var m := add(self, SHARDS[i])
		m.transform = Transform3D(middle.basis, middle * m.position)
		_let_go(m, true, first + TAU / SHARDS.size() * i + randf_range(-0.4, 0.4), randf_range(2.4, 3.2), randf_range(1.0, 3.0))
	for i in CRUMBS:
		var m := add(self, "crumb")
		m.transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.5)),
			middle.origin + Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), randf_range(-0.12, 0.12)))
		_let_go(m, false, randf() * TAU, randf_range(1.8, 5.0), randf_range(1.0, 6.0))


func _let_go(m: MeshInstance3D, heard: bool, way: float, fast: float, up: float) -> void:
	_loose.append({"node": m, "v": Vector3(cos(way) * fast, up, sin(way) * fast), 
		"spin": Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9)), "hits": 0, "heard": heard})


func _process(delta: float) -> void:
	for bit in _loose:
		if bit.hits < 3:
			_fall(bit, minf(delta, 0.03))


## Off the closed end of the cup, down its side, and a hop on the table.
func _fall(bit: Dictionary, delta: float) -> void:
	var m: MeshInstance3D = bit.node
	bit.v.y -= FALLS * delta
	var at: Vector3 = m.position + bit.v * delta
	var turned: Vector3 = bit.spin * delta
	m.basis = Basis.from_euler(turned) * m.basis
	var out := Vector2(at.x, at.z)
	var low := low_of(m)
	var top := Cup.HEIGHT + low
	if out.length() < Cup.RIM - 0.1 and at.y < top and m.position.y >= top - 0.12:
		at.y = top
		if bit.heard and bit.v.y < -2.0:
			cup.sounds.drop_in(self)
		bit.v.y = absf(bit.v.y) * BOUNCE
		# It never stays up there: the cup still has to move.
		var away := out.normalized() if out.length() > 0.05 else Vector2.RIGHT.rotated(randf() * TAU)
		var fast := maxf(Vector2(bit.v.x, bit.v.z).length(), 2.6)
		bit.v = Vector3(away.x * fast, maxf(bit.v.y, 1.6), away.y * fast)
	elif at.y < top - 0.05 and out.length() < Cup.RIM + 0.26:
		out = out.normalized() * (Cup.RIM + 0.26)
		at = Vector3(out.x, at.y, out.y)
	if out.length() > FAR:
		out = out.normalized() * FAR
		at = Vector3(out.x, at.y, out.y)
		bit.v *= Vector3(0.2, 1, 0.2)
	if at.y < low:
		at.y = low
		bit.hits += 1
		if bit.heard and bit.hits == 1:
			cup.sounds.set_down(self)
		bit.v = Vector3(bit.v.x * 0.35, absf(bit.v.y) * BOUNCE, bit.v.z * 0.35)
		bit.spin *= 0.5
		if bit.hits == 2: # it comes to lie on a side
			bit.hits = 3
			var flat := flattened(m.basis)
			m.basis = flat
			at.y = low_of(m)
	m.position = at


## How far a mesh reaches below its own middle, turned as it is.
static func low_of(m: MeshInstance3D) -> float:
	var low := 0.0
	for v in m.mesh.get_faces():
		low = maxf(low, -(m.basis * v).y)
	return low


## Turned as little as it takes for one of its own axes to be up.
static func flattened(b: Basis) -> Basis:
	var best := Vector3.UP
	for axis in [b.x, -b.x, b.y, -b.y, b.z, -b.z]:
		if axis.normalized().y > best.y or best == Vector3.UP:
			best = axis.normalized()
	var over := best.cross(Vector3.UP)
	return Basis(over.normalized(), best.angle_to(Vector3.UP)) * b if over.length() > 0.001 else b
