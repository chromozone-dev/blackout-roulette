## The revolver: the model, how its parts move and what that sounds like. It knows which chamber holds
## what, but decides nothing: whoever uses it says when to load, spin and pull the trigger.
##
## The muzzle points along -Z, up is +Y. Its middle is the cylinder's. assets/src/revolver_model.py
## makes the model; the sizes here are the same.
extends Node3D

signal turned_past # a chamber went by, spinning
signal fired(live: bool)

const Model = preload("../../../sdk/fx/model.gd")
const Sounds = preload("revolver_sounds.gd")

const MODEL := "assets/revolver.glb"
const PARTS := ["frame", "crane", "cylinder", "star", "hammer", "trigger", "round", "spent"]

const CHAMBERS := 6
const CHAMBER_R := 0.235                      # from the cylinder's axis to a chamber's
const SEAT := 0.378                           # where a round's base sits
const MUZZLE := Vector3(0, CHAMBER_R, -2.5)
const SWING_ANGLE := deg_to_rad(95)
const COCK_ANGLE := deg_to_rad(42)
const PULL_ANGLE := deg_to_rad(24)
const EJECT_SLIDE := 0.36

const EMPTY := 0
const LIVE := 1
const SPENT := 2

## Seconds.
const SWING := 0.17
const SHUT := 0.13
const COCK := 0.2
const SQUEEZE := 0.32 # the long pull that does the cocking too
const FALL := 0.03

var chambers: Array = [] # what each holds: EMPTY, LIVE or SPENT
var sounds := Sounds.new()

var open := 0.0:         # the cylinder: 0 shut, 1 out
	set(v):
		open = v
		_pose()
var turn := 0.0:         # chambers it has turned: `turn` whole puts that chamber on top
	set(v):
		turn = v
		_pose()
var cocked := 0.0:       # the hammer: 0 down, 1 back
	set(v):
		cocked = v
		_pose()
var pulled := 0.0:       # the trigger
	set(v):
		pulled = v
		_pose()
var ejected := 0.0:      # the star, and the rounds on it
	set(v):
		ejected = v
		_pose()

var _parts := {}         # name -> MeshInstance3D
var _meshes := {}
var _rounds: Array = []  # a MeshInstance3D per chamber


## False if the model can't be loaded. `folder`: the mod's.
func build(folder: String) -> bool:
	var parts := Model.load_parts(folder.path_join(MODEL))
	if not parts.has_all(PARTS):
		return false
	for name in ["frame", "crane", "hammer", "trigger"]:
		_add(self, name, parts[name])
	# They ride on the crane, which hangs from its own pivot.
	var axis := Node3D.new()
	axis.position = -_parts.crane.position
	_parts.crane.add_child(axis)
	_add(axis, "cylinder", parts.cylinder)
	_add(_parts.cylinder, "star", parts.star)
	for name in ["round", "spent"]:
		_meshes[name] = parts[name][0]
	for i in CHAMBERS:
		var r := MeshInstance3D.new()
		var a := TAU * i / CHAMBERS
		r.position = Vector3(CHAMBER_R * sin(a), CHAMBER_R * cos(a), SEAT + _parts.star.position.z)
		_parts.star.add_child(r)
		_rounds.append(r)
		chambers.append(EMPTY)
	sounds.setup(folder.path_join("assets"))
	_pose()
	return true


func _add(parent: Node3D, name: String, part: Array) -> void:
	var m := MeshInstance3D.new()
	m.mesh = part[0]
	m.position = part[1]
	parent.add_child(m)
	_parts[name] = m


func _pose() -> void:
	if _rounds.is_empty():
		return
	_parts.crane.rotation.z = open * SWING_ANGLE
	_parts.cylinder.rotation.z = turn * TAU / CHAMBERS
	_parts.star.position.z = ejected * EJECT_SLIDE
	_parts.hammer.rotation.x = cocked * COCK_ANGLE
	_parts.trigger.rotation.x = -pulled * PULL_ANGLE


# --- What's in it ---------------------------------------------------------------------------------------

func put(chamber: int, what: int) -> void:
	chambers[chamber] = what
	_rounds[chamber].mesh = _meshes.get({LIVE: "round", SPENT: "spent"}.get(what, ""))


## The chamber in line with the barrel, `ahead` turns from now.
func on_top(ahead := 0) -> int:
	return posmod(roundi(turn) + ahead, CHAMBERS)


## Where a round is, in the world: to put one in, or throw one out.
func seat_of(chamber: int) -> Transform3D:
	return _rounds[chamber].global_transform.orthonormalized()


func is_open() -> bool:
	return open > 0.5


# --- Working it: each returns when it's done ------------------------------------------------------------------

func swing_out() -> void:
	if cocked > 0.0:
		await let_down()
	sounds.play(self, "release")
	await get_tree().create_timer(0.07, false).timeout
	sounds.play(self, "open")
	var tw := create_tween()
	tw.tween_property(self, "open", 1.06, SWING).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "open", 0.98, 0.06)
	tw.tween_property(self, "open", 1.0, 0.05)
	await tw.finished


## Shuts it. It has to stop on a chamber, so if it's still turning the latch catches it on the next.
func swing_in() -> void:
	sounds.play(self, "shut")
	var tw := create_tween()
	tw.tween_property(self, "open", 0.0, SHUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "turn", ceilf(turn - 0.001), SHUT)
	await tw.finished


## A flick: `steps` chambers go by, slowing down, with a tick for each.
func spin(steps: int, seconds := 2.4) -> void:
	var from := roundf(turn)
	var tw := create_tween()
	tw.tween_method(func(x: float):
		var before := floori(turn + 0.5)
		var speed := (from + steps * _slowing(x) - turn) / maxf(get_process_delta_time(), 0.001)
		turn = from + steps * _slowing(x)
		if floori(turn + 0.5) != before:
			var k := clampf(speed / 25.0, 0.0, 1.0)
			sounds.play(self, "tick", lerpf(-7.0, 0.0, k), randf_range(0.96, 1.04) * lerpf(0.94, 1.08, k))
			turned_past.emit(), 0.0, 1.0, seconds)
	await tw.finished
	turn = from + steps


static func _slowing(x: float) -> float:
	return 1.0 - pow(1.0 - x, 2.4)


func insert(chamber: int) -> void:
	put(chamber, LIVE)
	sounds.play(self, "insert")
	var r: MeshInstance3D = _rounds[chamber]
	var home := r.position
	r.position.z += 0.75
	var tw := create_tween()
	tw.tween_property(r, "position:z", home.z + 0.1, 0.1)
	tw.tween_property(r, "position:z", home.z, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished


## Pushes everything out. Returns what was in there: [[what, where it was]], in the world.
func eject() -> Array:
	sounds.play(self, "eject")
	var tw := create_tween()
	tw.tween_property(self, "ejected", 1.0, 0.07)
	await tw.finished
	var out := []
	for i in CHAMBERS:
		if chambers[i] != EMPTY:
			out.append([chambers[i], seat_of(i)])
			put(i, EMPTY)
	_back_in()
	return out


func _back_in() -> void:
	var tw := create_tween()
	tw.tween_interval(0.08)
	tw.tween_property(self, "ejected", 0.0, 0.09)


## The hammer comes back and turns the next chamber into line.
func cock() -> void:
	if cocked > 0.0:
		return
	sounds.play(self, "cock")
	await _bring_up(COCK)


func _bring_up(seconds: float) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "cocked", 1.0, seconds).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "turn", roundf(turn) + 1.0, seconds * 0.85).set_trans(Tween.TRANS_SINE)
	await tw.finished


## Thumb on the hammer, down without a shot.
func let_down() -> void:
	sounds.play(self, "index")
	var tw := create_tween()
	tw.tween_property(self, "cocked", 0.0, 0.18)
	await tw.finished


## The trigger. Cocked, it only has to let go; if not, the long pull does it all.
func pull() -> void:
	if cocked < 1.0:
		sounds.play(self, "index", -3.0)
		create_tween().tween_property(self, "pulled", 1.0, SQUEEZE)
		await _bring_up(SQUEEZE)
	else:
		var tw := create_tween()
		tw.tween_property(self, "pulled", 1.0, 0.07)
		await tw.finished
	var fall := create_tween()
	fall.tween_property(self, "cocked", 0.0, FALL)
	await fall.finished
	var chamber := on_top()
	var live: bool = chambers[chamber] == LIVE
	if live:
		put(chamber, SPENT)
		sounds.bang(self)
	else:
		sounds.play(self, "fall")
	fired.emit(live)
	create_tween().tween_property(self, "pulled", 0.0, 0.16).set_delay(0.12)
