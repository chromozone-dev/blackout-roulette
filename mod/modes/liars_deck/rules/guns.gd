## Everyone's own revolver: six chambers, one live, spun once. Nobody spins it again until it has gone off, so every click
## makes the next pull worse. Pure logic, and only the host has one: it knows where the rounds are.
extends RefCounted

const CHAMBERS := 6

var clicks := {}      # socket -> how many since it was loaded. Everyone can count those
var _live_at := {}    # socket -> which pull it goes off on, from 0. SECRET: never pass this on, print it or put it in an event
var _rng: RandomNumberGenerator


func _init(sockets: Array, rng: RandomNumberGenerator) -> void:
	_rng = rng
	for s in sockets:
		_load(s)


## The next chamber. True: it goes off, and it's loaded and spun again.
func pull(socket: int) -> bool:
	var live: bool = clicks[socket] == _live_at[socket]
	if live:
		_load(socket)
	else:
		clicks[socket] += 1
	return live


## Testing: everyone's has clicked this often.
func wear(times: int) -> void:
	for s in clicks:
		clicks[s] = times
		_live_at[s] = _rng.randi_range(times, CHAMBERS - 1)


## Testing: whatever's pulled next goes off.
func rig() -> void:
	for s in _live_at:
		_live_at[s] = clicks[s]


func _load(socket: int) -> void:
	clicks[socket] = 0
	_live_at[socket] = _rng.randi_range(0, CHAMBERS - 1)


## How it's shown to everyone: "2/6" have clicked, and nothing before the first. After "5/6" there's only the live left.
static func count(clicks_so_far: int) -> String:
	return "%d/%d" % [clicks_so_far, CHAMBERS] if clicks_so_far > 0 else ""


## One in how many the next pull is, after this many clicks.
static func one_in(clicks_so_far: int) -> int:
	return CHAMBERS - clicks_so_far
