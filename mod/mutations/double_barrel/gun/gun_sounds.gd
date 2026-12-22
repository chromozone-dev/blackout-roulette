## What the double barrel sounds like as it breaks open and snaps shut.
##
## Built in layers (sdk/fx/sound_layers.gd) from the game's own gun recordings, with a low thump of ours
## under them for the weight.
extends RefCounted

const Layers = preload("../../../sdk/fx/sound_layers.gd")

const BACK := "res://audio/rack shotgun_back.ogg"
const FORWARD := "res://audio/rack shotgun_forward.ogg"
const LATCH := "res://audio/shell latch1.ogg"
const THUMP := "shotgun_thump.wav"
const INSERT := "res://audio/load single shell.ogg"

## The barrels take 0.2 s either
## way (double_barrel_gun.gd's SWING), so the heavy part of each lands there.
const LAYERS := {
	"open": [[0.0, LATCH, 0.0, 0.125, 0.87, -6.5], [0.152, BACK, 0.09, 0.0, 0.75, 0.5], [0.2, THUMP, 0.0, 0.0, 0.92, -1.0]],
	"shut": [[0.035, FORWARD, 0.0, 0.0, 0.755, 0.5], [0.19, THUMP, 0.0, 0.0, 0.92, 2.0], [0.217, LATCH, 0.0, 0.125, 0.8, -4.5]],
}


## Every sound it needs: name -> AudioStream. Empty if one is missing.
static func load_all(assets: String) -> Dictionary:
	var out := Layers.load_all(LAYERS, assets)
	var insert := Layers.load_one(INSERT, assets)
	if not out.is_empty() and insert != null:
		out[INSERT] = insert
	return out


static func swing(parent: Node, streams: Dictionary, opening: bool, volume_db: float, bus := &"Master") -> void:
	Layers.play(parent, streams, LAYERS["open" if opening else "shut"], volume_db, bus)
