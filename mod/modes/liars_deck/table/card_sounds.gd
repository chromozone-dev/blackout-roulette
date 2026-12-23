## What cards sound like, in layers (sdk/fx/sound_layers.gd) of the game's own recordings: a cigarette pack sliding
## and hands grabbing at things are all swish and no thump, and there are dry little ticks at the end of one.
extends RefCounted

const Layers = preload("../../../sdk/fx/sound_layers.gd")

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const I := "res://multiplayer/audio/item audio/"

const SLIDE := I + "mp_place down item id 4 cigarettes.ogg" # 0.02 to 0.16: an even swish
const GRAB1 := M + "mp_item grab1.ogg"                      # 0.05 to 0.22: a softer one
const GRAB2 := M + "mp_item grab2.ogg"                      # 0.06 to 0.15: a short, hard one
const SOFT := A + "check item_place down.ogg"               # something soft on the table

##   slide   dealt, along the table                    land    and there it lies
##   take    a handful picked up and spread             lower   put down again
##   choose  one pushed up out of the fan               back    and in again
##   throw   a card or more on their way to the table   slap    down they go
##   flip    turned over                                square  the deck tapped straight on the table
const LAYERS := {
	"slide": [[0.0, SLIDE, 0.025, 0.1, 1.35, 2.0]],
	"land": [[0.0, GRAB2, 0.062, 0.03, 1.5, -9.0], [0.0, SOFT, 0.028, 0.04, 1.7, 3.0]],
	"take": [[0.0, GRAB1, 0.04, 0.2, 1.1, 2.0], [0.05, SLIDE, 0.02, 0.12, 0.95, -2.0]],
	"lower": [[0.0, SLIDE, 0.05, 0.09, 1.1, -2.0], [0.12, SOFT, 0.028, 0.06, 1.2, 8.0], [0.12, GRAB2, 0.065, 0.03, 1.2, -10.0]],
	"choose": [[0.0, SLIDE, 0.09, 0.045, 1.6, -3.0]],
	"back": [[0.0, SLIDE, 0.05, 0.045, 1.3, -6.0]],
	"throw": [[0.0, GRAB1, 0.1, 0.12, 1.3, -1.0]],
	"slap": [[0.0, GRAB2, 0.062, 0.05, 1.15, 0.0], [0.0, SOFT, 0.028, 0.08, 1.15, 13.0], [0.012, SLIDE, 0.11, 0.05, 1.2, -4.0]],
	"flip": [[0.0, SLIDE, 0.04, 0.07, 1.5, -2.0], [0.24, GRAB2, 0.062, 0.035, 1.35, -3.0], [0.24, SOFT, 0.028, 0.05, 1.4, 7.0]],
	"square": [[0.0, SOFT, 0.028, 0.07, 1.3, 10.0], [0.0, GRAB2, 0.062, 0.03, 0.95, -6.0]],
}
const TICK := [GRAB2, 0.063, 0.014] # a card's edge let go: only the start of the hard one

var bus := &"Master"
var volume_db := 0.0
var _streams := {}


## False if the game's files aren't where they were: they're silent then.
func setup(assets: String) -> bool:
	_streams = Layers.load_all(LAYERS, assets)
	return not _streams.is_empty()


func play(parent: Node, name: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.is_empty():
		Layers.play(parent, _streams, LAYERS[name], volume_db + db, bus, pitch * randf_range(0.96, 1.04))


## Two halves let go into each other: slowly, faster, and the last few on their own. Takes this long.
func riffle(parent: Node, cards: int, seconds: float) -> void:
	if _streams.is_empty():
		return
	var layers := [[0.0, GRAB1, 0.05, minf(0.17, seconds), 0.9, -8.0]]
	for i in cards:
		var t := (i + 0.5) / cards
		layers.append([seconds * (0.5 - 0.5 * cos(PI * t)) * randf_range(0.97, 1.03), TICK[0], TICK[1], TICK[2], randf_range(1.25, 1.6), randf_range(-9.0, -4.0)])
	Layers.play(parent, _streams, layers, volume_db, bus)
