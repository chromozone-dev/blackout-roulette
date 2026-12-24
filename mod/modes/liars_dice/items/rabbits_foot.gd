## The Rabbit's Foot: you rub it over your own cup for luck, shake, and have five new dice. The bid on the table stays
## what it was, so everyone has to work out why you did that.
## assets/src/rabbits_foot_model.py makes the model; the sizes here are the same.
##
## result: {mine, dice: the new ones (only on your machine), seed: how they lie (see cup.gd's put())}.
extends "cup_act.gd"

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"
const CHAIN := A + "pick up handcuffs.ogg"

const SOLE := 0.2                       # it's this far under the middle
const RING := Vector3(0, 0.287, 0.955)  # the chain hangs from here
const BALLS := 12
const BALL := 0.036
const LINK := 0.084                     # from one ball to the next
const FALLS := 70.0

const PITCH := -0.3                     # toes down while it rubs
const ACROSS := 0.75                    # and turned, so everyone sees what it is
const TOUCHES := Vector3(0.36, 2.82, 0.4) # its middle, so the toes just reach the closed end of the cup
const AWAY := Vector3(2.0, 0.6, 7.0)
const STROKES := 3
const STROKE := 0.38                    # seconds, there and back

const LYING := 0.84                     # smaller on the table, or it wouldn't fit between the others
const SHAKES := 0.8
const LOOKS := 1.1                      # how long you look at what you've got

var _balls: Array[Node3D] = []
var _was: Array[Vector3] = []           # where each ball was a moment ago, for how fast it goes


func model() -> String:
	return "rabbits_foot.glb"


##   in, away  the chain, and a hand closing on fur         rub  dry fur over leather         down  it lands on the table
func sounds() -> Dictionary:
	return {
		"down": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.0, 0.3, 0.7, 0.0], [0.03, CHAIN, 0.255, 0.1, 1.2, 14.0]],
		"in": [[0.0, I + "mp_pick up item id 4 cigarettes.ogg", 0.05, 0.24, 0.8, 1.0], [0.06, CHAIN, 0.255, 0.1, 1.25, 16.0], [0.2, CHAIN, 0.255, 0.08, 1.4, 12.0]],
		"rub": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.02, 0.22, 0.72, 0.0], [0.03, M + "mp_item grab2.ogg", 0.03, 0.12, 0.6, -8.0], [0.16, CHAIN, 0.255, 0.06, 1.5, 8.0]],
		"away": [[0.0, CHAIN, 0.255, 0.1, 1.1, 14.0], [0.05, I + "mp_pick up item id 4 cigarettes.ogg", 0.12, 0.2, 0.7, 0.0]],
	}


func seconds() -> float:
	return 5.8


func moments() -> Array:
	return [0.4, 1.2, 1.55, 2.2, 3.0, 4.6]


func results() -> Array:
	return [{"mine": true, "dice": [1, 5, 5, 2, 1], "seed": 21}, {"mine": false, "seed": 21}]


func assemble() -> void:
	add(prop, "foot")
	for i in BALLS:
		var b := add(self, "bead")
		b.hide()
		_balls.append(b)
		_was.append(Vector3.ZERO)


## Lying on its sole across its place, the chain around it.
func standing() -> Node3D:
	var root := Node3D.new()
	for part in ["foot", "chain"]:
		var m := add(root, part)
		m.basis = Basis(Vector3.UP, 0.75).scaled(Vector3.ONE * LYING)
		m.position = Vector3(-0.03, SOLE, -0.03) * LYING
	return root


func use(result: Dictionary) -> void:
	var mine: bool = result.get("mine", false)
	prop.transform = there(AWAY, Vector3(0.5, 0.5, 0.2))
	prop.show()
	_hang()
	if mine:
		look.emit(Vector3(0.9, 4.3, 6.6), Vector3(0, 1.9, 0.4), FOV)
	sound("in")
	await bring(prop, Vector3(0.6, 2.7, 3.1), Vector3(0.1, 0.95, 0.1), 0.45, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await wait(0.12)
	await bring(prop, _rubbing(0.0)[0], _rubbing(0.0)[1], 0.34, Tween.TRANS_SINE, Tween.EASE_IN_OUT, 0.12)
	for i in STROKES:
		sound("rub", -1.5 * (i % 2), 1.0 + 0.07 * (i % 2))
		var tw := create_tween()
		tw.tween_method(func(k: float):
			var pose := _rubbing(k)
			prop.transform = there(pose[0], pose[1])
			_lean(0.012 * sin(k * TAU)), 0.0, 1.0, STROKE)
		await tw.finished
	_lean(0.0)
	sound("away")
	await bring(prop, TOUCHES + Vector3(0.5, 0.5, 0.9), Vector3(-0.1, 0.6, -0.1), 0.18, Tween.TRANS_QUAD, Tween.EASE_IN)
	_put_away()
	await wait(0.12)
	var values: Array = result.get("dice", [])
	if values.is_empty():
		values.resize(cup.values.size())
		values.fill(0)
	cup.put(values, result.get("seed", -1))
	if mine:
		look.emit(Vector3(0.5, 3.6, 7.0), Vector3(0, 1.5, 0), FOV)
	grabbed.emit(2)
	await cup.shake(SHAKES)
	grabbed.emit(1)
	await cup.slam()
	grabbed.emit(0)
	if mine:
		look.emit(Vector3(0.0, 2.9, 5.0), Vector3(0, 0.35, 0.1), FOV)
		await cup.peek()
		await wait(LOOKS)
		looked.emit()
		await cup.lower()


func _put_away() -> void:
	await bring(prop, AWAY, Vector3(0.5, 0.4, 0.2), 0.36, Tween.TRANS_QUAD, Tween.EASE_OUT)
	prop.hide()
	_hang()


## Where it is during a stroke, 0 to 1: once around, and turning with it like a wrist does.
static func _rubbing(k: float) -> Array:
	var a := k * TAU
	return [TOUCHES + Vector3(0.22 * sin(a), 0.0, 0.18 * (1.0 - cos(a)) - 0.1), Vector3(PITCH, ACROSS + 0.2 * sin(a + 0.6), 0.05 * sin(a))]


## The cup gives a little.
func _lean(by: float) -> void:
	cup.body().transform = Transform3D(Basis(Vector3.BACK, by), Vector3(0, Cup.HEIGHT / 2, 0))


# --- The chain ------------------------------------------------------------------------------------------------------

## Straight down from the ring, or gone if the foot is.
func _hang() -> void:
	for i in BALLS:
		_balls[i].visible = prop.visible
		_balls[i].position = prop.transform * RING + Vector3(0, -LINK * (i + 0.6), 0)
		_was[i] = _balls[i].position


func _process(delta: float) -> void:
	if not prop.visible or delta <= 0.0:
		return
	var step := minf(delta, 1.0 / 30.0)
	for i in BALLS:
		var at := _balls[i].position
		var going := ((at - _was[i]) * 0.93).limit_length(0.12)
		_was[i] = at
		_balls[i].position = at + going + Vector3(0, -FALLS * step * step, 0)
	var ring: Vector3 = prop.transform * RING
	for n in 10: # each as far from the next as the chain is long
		for i in BALLS:
			var before := ring if i == 0 else _balls[i - 1].position
			var off := _balls[i].position - before
			var wrong := off.normalized() * (off.length() - LINK)
			if i == 0:
				_balls[i].position -= wrong
			else:
				_balls[i].position -= wrong / 2
				_balls[i - 1].position += wrong / 2
		for b in _balls:
			b.position = _outside(b.position)


## Not in the cup, and not in the table.
static func _outside(at: Vector3) -> Vector3:
	at.y = maxf(at.y, BALL)
	var from_middle := Vector2(at.x, at.z)
	var leather := wall(at.y) + 0.06 + BALL
	if at.y >= Cup.HEIGHT + BALL or from_middle.length() >= leather:
		return at
	if at.y > Cup.HEIGHT - 0.1: # on top of it
		return Vector3(at.x, Cup.HEIGHT + BALL, at.z)
	from_middle = from_middle.normalized() * leather
	return Vector3(from_middle.x, at.y, from_middle.y)
