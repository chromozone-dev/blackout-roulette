## What the cup and the dice sound like, in layers (sdk/fx/sound_layers.gd) of the game's own recordings.
## A die is one bounce of a dropped shell: a short dry clack once its ring is cut off. Leather on the table is
## something soft and heavy being put down there.
extends RefCounted

const Layers = preload("../../../sdk/fx/sound_layers.gd")

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"

##   scrape  the near rim comes up off the table      lower   and down again
##   lift    the whole cup comes off                  aside   and lies down next to the dice
const LAYERS := {
	"thump": [[0.0, A + "check item_place down.ogg", 0.018, 0.1, 0.8, 13.0]],
	"slam": [[0.0, M + "mp_item briefcase first person take.ogg", 0.229, 0.15, 0.86, 1.0], [0.0, M + "mp_shell sequence hide1.ogg", 1.676, 0.1, 0.72, -5.0],
		[0.0, A + "check item_place down.ogg", 0.018, 0.16, 0.62, 15.0]],
	"scrape": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.02, 0.22, 0.56, 2.0], [0.02, I + "mp_pick up item id 4 cigarettes.ogg", 0.16, 0.16, 0.7, 3.0]],
	"lower": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.05, 0.08, 0.62, -3.0], [0.11, A + "check item_place down.ogg", 0.018, 0.14, 0.78, 14.0]],
	"lift": [[0.0, I + "mp_place down item id 4 cigarettes.ogg", 0.04, 0.07, 0.6, 0.0], [0.0, A + "check item_pickup.ogg", 0.0, 0.2, 0.75, 13.0], [0.03, M + "mp_item grab1.ogg", 0.04, 0.14, 0.6, -3.0]],
	"aside": [[0.0, A + "check item_place down.ogg", 0.018, 0.16, 0.7, 15.0], [0.0, I + "mp_place down item id 5 beer.ogg", 0.02, 0.05, 0.8, -4.0],
		[0.11, I + "mp_place down item id 4 cigarettes.ogg", 0.05, 0.12, 0.5, -8.0]],
}

## [recording, where the bounce is, dB that make them all as loud]. Picked for being dry: hardly anything after
## the first hundredth of a second, and no note in it. The other bounces ring like a shell.
const DROP := M + "mp_shell drop%d.ogg"
const CLACKS := [[DROP % 3, 0.476, 14.0], [DROP % 6, 0.358, -1.0], [DROP % 6, 0.539, 3.0], [DROP % 7, 0.438, 3.0], [DROP % 8, 0.351, -2.0],
	[DROP % 8, 0.518, 5.5], [DROP % 9, 0.755, 4.0], [DROP % 10, 0.684, -2.0], [DROP % 10, 0.790, 9.0]]
## Seconds. A speaker takes one buffer to get up to its volume, which would swallow a clack: start in the silence before it.
const EARLY := 0.014
const CLACK := 0.045 # then it fades; what comes after is the shell ringing

var bus := &"Master"
var volume_db := 0.0
var _streams := {}
var _last := -1


## False if the game's files aren't where they were: they're silent then.
func setup(assets: String) -> bool:
	_streams = Layers.load_all(LAYERS, assets)
	if _streams.is_empty():
		return false
	for c in CLACKS:
		_streams[c[0]] = Layers.load_one(c[0], assets)
		if _streams[c[0]] == null:
			_streams = {}
			return false
	return true


func play(parent: Node, name: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.is_empty():
		Layers.play(parent, _streams, LAYERS[name], volume_db + db, bus, pitch)


## The dice hit the leather as the cup jerks: `dice` of them, almost together, and the cup's own thud.
func rattle(parent: Node, dice: int, db := 0.0) -> void:
	var at := 0.0
	var hits := []
	for i in dice:
		hits.append([at, randf_range(-7.0, -1.0), randf_range(0.72, 0.98)])
		at += randf_range(0.006, 0.04)
	_clacks(parent, hits, db)
	play(parent, "thump", db - randf_range(7.0, 11.0), randf_range(0.9, 1.15))


## The cup hits the table, the dice a moment later.
func slam(parent: Node, dice: int) -> void:
	play(parent, "slam", 0.0, randf_range(0.97, 1.03))
	_clacks(parent, range(dice).map(func(i): return [0.012 + 0.022 * i + randf_range(0.0, 0.012), randf_range(-6.0, -2.0), randf_range(0.76, 0.92)]))


## The last of them come to rest under it.
func settle(parent: Node) -> void:
	var at := 0.0
	var hits := []
	for i in randi_range(3, 4):
		hits.append([at, -6.0 - 4.0 * i, randf_range(0.8, 0.95)])
		at += randf_range(0.05, 0.1) / (1.0 + 0.4 * i)
	_clacks(parent, hits)


## One die, put down by hand.
func set_down(parent: Node) -> void:
	_clacks(parent, [[0.0, -4.0, randf_range(0.95, 1.05)], [randf_range(0.035, 0.05), -15.0, 1.1]])


## One die, back in the cup.
func drop_in(parent: Node) -> void:
	_clacks(parent, [[0.0, -5.0, randf_range(0.75, 0.9)], [randf_range(0.04, 0.07), -12.0, randf_range(0.8, 0.95)]])
	play(parent, "thump", -10.0, randf_range(1.1, 1.3))


## One die thrown across the table: die.gd's roll() touches it just after these moments (EARLY, and a frame or two).
func roll(parent: Node) -> void:
	_clacks(parent, [[0.1, -1.0, 0.95], [0.23, -4.0, 1.02], [0.34, -7.0, 1.0], [0.44, -10.0, 1.06], [0.53, -13.0, 0.98]].map(
		func(h): return [h[0], h[1], h[2] * randf_range(0.96, 1.04)]))


## hits: [when, dB, pitch]. Never the same recording twice in a row.
func _clacks(parent: Node, hits: Array, db := 0.0) -> void:
	if _streams.is_empty():
		return
	var layers := []
	for h in hits:
		_last = (_last + randi_range(1, CLACKS.size() - 1)) % CLACKS.size()
		var c: Array = CLACKS[_last]
		layers.append([h[0], c[0], c[1] - EARLY, EARLY / h[2] + CLACK, h[2], h[1] + c[2]])
	Layers.play(parent, _streams, layers, volume_db + db, bus)
