## What the double barrel sounds like as it breaks open and snaps shut.
##
## Built in layers, mostly from the game's own gun recordings, played from the game's files while
## it runs (never copied into the mod), with a low thump of ours under them for the weight.
extends RefCounted

const Wav = preload("../../../sdk/fx/wav.gd")

const BACK := "res://audio/rack shotgun_back.ogg"
const FORWARD := "res://audio/rack shotgun_forward.ogg"
const LATCH := "res://audio/shell latch1.ogg"
const THUMP := "shotgun_thump.wav"
const INSERT := "res://audio/load single shell.ogg"

## Layers: [starts at, sound, from, for (0: to its end), pitch, dB]. The barrels take 0.2 s either
## way (double_barrel_gun.gd's SWING), so the heavy part of each lands there.
const LAYERS := {
	"open": [[0.0, LATCH, 0.0, 0.125, 0.87, -6.5], [0.152, BACK, 0.09, 0.0, 0.75, 0.5], [0.2, THUMP, 0.0, 0.0, 0.92, -1.0]],
	"shut": [[0.035, FORWARD, 0.0, 0.0, 0.755, 0.5], [0.19, THUMP, 0.0, 0.0, 0.92, 2.0], [0.217, LATCH, 0.0, 0.125, 0.8, -4.5]],
}


## Every sound it needs: name -> AudioStream. Empty if one is missing.
static func load_all(assets: String) -> Dictionary:
	var out := {}
	for swing in LAYERS.values():
		for layer in swing:
			var file: String = layer[1]
			var stream: AudioStream = null
			if not file.begins_with("res://"):
				stream = Wav.load_file(assets.path_join(file))
			elif ResourceLoader.exists(file):
				stream = load(file)
			if stream == null:
				return {}
			out[file] = stream
	if ResourceLoader.exists(INSERT):
		out[INSERT] = load(INSERT)
	return out


static func swing(parent: Node, streams: Dictionary, opening: bool, volume_db: float, bus := &"Master") -> void:
	for l in LAYERS["open" if opening else "shut"]:
		_layer(parent, streams[l[1]], l, volume_db, bus)


static func _layer(parent: Node, stream: AudioStream, l: Array, volume_db: float, bus: StringName) -> void:
	if l[0] > 0.0:
		await parent.get_tree().create_timer(l[0], false).timeout
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			return
	var s := speak(parent, stream, volume_db + l[5], l[4], bus, l[2])
	if l[3] > 0.0: # only its beginning
		var fade := s.create_tween()
		fade.tween_interval(l[3])
		fade.tween_property(s, "volume_db", -60.0, 0.03)
		fade.tween_callback(s.queue_free)


## Once, on a speaker like the game's: 2D and unpanned. A plain player comes out 9 dB louder at the
## same volume.
static func speak(parent: Node, stream: AudioStream, volume_db: float, pitch := 1.0, bus := &"Master", from := 0.0) -> AudioStreamPlayer2D:
	var s := AudioStreamPlayer2D.new()
	s.panning_strength = 0.0
	s.stream = stream
	s.volume_db = volume_db
	s.pitch_scale = pitch
	s.bus = bus
	parent.add_child(s)
	s.finished.connect(s.queue_free)
	s.play(from)
	return s
