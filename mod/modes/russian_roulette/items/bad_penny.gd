## The Bad Penny: whoever used it flips it up over the table, where everyone sees it come down.
## Heads (the skull): the gun passes them by. Tails: they pull twice.
##
## It tumbles down, bounces, spins on its edge, sways between the two and all but stops, dead upright. Up
## to there (FALL) both results are the same to the last hair, and so are the sounds, start to end.
extends "../../../sdk/fx/act.gd"

const G := "res://audio/"
const M := "res://multiplayer/audio/main audio/"

const R := 0.55      # the coin: radius, half its thickness (bad_penny_model.py)
const HALF := 0.075

# When, in seconds.
const HIT := 0.8     # it comes down on the table
const LAND := 1.1    # and again, from the bounce, on its edge
const FALL := 2.02   # it goes over
const FLAT := 2.62   # it's down
const END := 3.65

const TOP := 3.0     # how high it goes
const BOUNCE := 0.34
const HOP := 0.05    # the last little one, as it lands on its edge
const HOP_TIME := 0.12
const TUMBLES := 5   # whole turns in the air, before the bounce
const SWAY := 0.5    # how far it leans over while it spins, at most (radians, about)
const SWAYS := 2.0   # there and back
const SLOWING := 1.8 # the higher, the more they slow down

# Which way it's facing while it stands on its edge.
const EDGE_ON := PI / 2 - 0.2 # when it goes over: just past edge-on to the viewer, so the last sways show a sliver
const SPIN := 6.6            # how far it spins before that, on top of CREEP
const CREEP := 0.6           # how fast it still turns by then (radians a second)
# The rattle: where it touches the table runs round, faster and faster.
const WHIRL := 55.0          # at the end (radians a second)
# What that turns the face by: about what a coin that rolls would, and it leaves it the right way up for the viewer.
const FACE_TURN := 1.5
const TICKS := 6             # a turn

const COIN_Z := 0.17         # where the leaning coin's middle is, and the stack's, so the two together are in the middle
const STACK_Z := -0.23
const LEAN := 1.01           # how it leans there: 58 degrees from flat

var from := Vector3(0, 1.0, 4.0) # where it's flipped from. Set it before use().


func model() -> String:
	return "bad_penny.glb"


func stage() -> String:
	return TABLE


func seconds() -> float:
	return END


func moments() -> Array:
	return [0.35, 1.0, 1.5, 1.75, 2.3, 3.2]


func results() -> Array:
	return [{"heads": true}, {"heads": false}]


func assemble() -> void:
	add(prop, "coin")


## Leaning on a few ordinary coins, the skull to the front: flat on the table it'd be easy to miss.
func standing() -> Node3D:
	var root := Node3D.new()
	add(root, "stack").position.z = STACK_Z
	var coin := add(root, "coin")
	coin.transform = Transform3D(Basis(Vector3.RIGHT, LEAN), Vector3(0, clearance(cos(LEAN)), COIN_Z))
	return root


func use(result: Dictionary) -> void:
	var heads: bool = result.get("heads", true)
	var due := cues()
	prop.transform = pose(0.0, from, heads)
	prop.show()
	var tw := create_tween()
	tw.tween_method(func(t: float):
		prop.transform = pose(t, from, heads)
		while not due.is_empty() and due[0][0] <= t: # by the same clock, so they stay together
			var c: Array = due.pop_front()
			sound(c[1], c[2], c[3]), 0.0, END, END)
	await tw.finished
	prop.hide()


# --- How it moves -----------------------------------------------------------------------------------------------

## Where it is `t` seconds after it's flipped: its middle, and turned from lying flat, heads up, the right way
## up for the viewer at +Z.
static func pose(t: float, flipped_from: Vector3, heads: bool) -> Transform3D:
	var away := Vector3(flipped_from.x, 0, flipped_from.z)
	var short := away.limit_length(4.0) * 0.07       # it comes down a little short,
	var past := away.limit_length(4.0) * -0.03       # bounces over, and wanders back
	var start_way := EDGE_ON + CREEP * (FALL - LAND) + SPIN # which way heads faces as it lands on its edge
	# Heads leans towards `way`, by `lean`: 0 is flat with heads up, PI is flat with tails up. `roll` turns
	# the coin around its own middle first.
	var way := EDGE_ON
	var lean := PI / 2
	var roll := 0.0
	var middle := Vector3.ZERO
	if t < LAND:
		var thrown := atan2(away.x, away.z)
		thrown = start_way + fposmod(thrown - start_way, TAU)
		roll = 4.0 * (LAND - t)
		var tilted := 1.3 # as it hits
		if t < HIT:
			way = thrown
			lean = (TUMBLES * TAU + tilted) * t / HIT
			middle = flipped_from.lerp(short, t / HIT)
			middle.y = _thrown(t, flipped_from.y, clearance(cos(tilted)))
		else:
			var u := (t - HIT) / (LAND - HIT)
			way = lerpf(thrown, start_way, u)
			lean = lerpf(tilted, TAU + PI / 2, u)
			middle = short.lerp(past, u)
			middle.y = lerpf(clearance(cos(tilted)), R, u) + 4.0 * BOUNCE * u * (1.0 - u)
	elif t < FALL:
		var s := (t - LAND) / (FALL - LAND)
		way = EDGE_ON + CREEP * (FALL - t) + SPIN * pow(1.0 - s, 4.0)
		# Side to side, wider and slower each time, until it stands still.
		lean += minf(SWAY, 0.08 + 0.6 * s) * sin(TAU * SWAYS * (1.0 - pow(1.0 - s, SLOWING)))
		middle = past * pow(1.0 - s, 2.0)
		var h := clampf((t - LAND) / HOP_TIME, 0.0, 1.0)
		middle.y = 4.0 * HOP * h * (1.0 - h)
	else:
		var u := clampf((t - FALL) / (FLAT - FALL), 0.0, 1.0)
		var over := PI / 2 * pow(1.0 - pow(u, 1.6), 2.0)
		way = EDGE_ON - whirled(u)
		var faces := EDGE_ON - FACE_TURN * (1.0 - pow(1.0 - u * u, 4.75))
		lean = over if heads else PI - over
		roll = faces - way if heads else way - faces
	var turned := Basis(Vector3.UP, way) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, roll)
	var lowest := clearance(turned.y.y)
	middle.y = maxf(middle.y, lowest) if t < LAND else middle.y + lowest
	return Transform3D(turned, middle)


## How high its middle is when it touches the table; `up` is how far heads faces up, 1 to -1.
static func clearance(up: float) -> float:
	return R * sqrt(maxf(0.0, 1.0 - up * up)) + HALF * absf(up)


## How far round the point it rolls on has gone, `u` (0 to 1) into the fall.
static func whirled(u: float) -> float:
	return (FLAT - FALL) * (CREEP * u + (WHIRL - CREEP) * pow(u, 2.6) / 2.6)


## Its height in the air: up to TOP and down to `to` at HIT.
static func _thrown(t: float, height: float, to: float) -> float:
	var top := maxf(TOP, height + 0.5)
	var up := sqrt(top - height)
	var down := sqrt(top - to)
	var peak := HIT * up / (up + down)
	return top - (top - height) * pow((t - peak) / peak, 2.0) if t < peak else top - (top - to) * pow((t - peak) / (HIT - peak), 2.0)


# --- What it sounds like --------------------------------------------------------------------------------------------

## [[when, which, dB, pitch]], in order. They don't depend on the result: that would be telling.
static func cues() -> Array:
	var out := [[0.0, "flick", 0.0, 1.0], [HIT, "hit", 0.0, 1.0], [LAND, "land", 0.0, 1.0], [LAND + HOP_TIME, "tick", -1.0, 1.04]]
	for sway in 3: # it chatters each time it's leaned as far as it'll go; then nothing, until it falls
		var s := 1.0 - pow(1.0 - (sway + 1.5) / (2.0 * SWAYS), 1.0 / SLOWING)
		out.append([lerpf(LAND, FALL, s), "tick", -7.0, 0.9 - 0.04 * sway])
	var next := TAU / TICKS
	for i in 201:
		var u := i / 200.0
		if whirled(u) >= next:
			next += TAU / TICKS
			out.append([lerpf(FALL, FLAT, u), "tick", -2.0 - 9.0 * u * u, 0.94 + 0.3 * u + (0.05 if out.size() % 2 == 0 else 0.0)])
	out.append([FLAT, "down", 0.0, 1.0])
	return out


func sounds() -> Dictionary:
	var ping := G + "grab3.ogg"               # at 0.622 a small piece of metal rings out on its own
	var knock := G + "drop shotgun testr.ogg" # something heavy and iron, put down hard
	var click := M + "mp_centerpiece latch open.ogg"
	return {
		"flick": [[0.0, ping, 0.62, 0.0, 1.0, 21.0], [0.0, click, 0.204, 0.04, 1.4, 9.0]],
		"hit": [[0.0, knock, 0.031, 0.034, 1.3, 4.0], [0.0, M + "mp_shell drop1.ogg", 0.373, 0.045, 0.8, 5.0], [0.0, ping, 0.62, 0.2, 0.8, 20.0]],
		"land": [[0.0, knock, 0.031, 0.03, 1.6, -1.0], [0.0, ping, 0.62, 0.14, 0.9, 17.0]],
		"tick": [[0.0, click, 0.204, 0.04, 1.2, 10.0], [0.0, ping, 0.62, 0.05, 0.84, 16.0]],
		"down": [[0.0, knock, 0.031, 0.03, 1.45, -1.0], [0.0, ping, 0.62, 0.1, 0.72, 14.0]],
	}
