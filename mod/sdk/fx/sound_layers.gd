## Sounds built in layers, mostly from the game's own recordings, played from the game's files while it
## runs (never copied into the mod), with ours among them where the game has nothing that fits.
##
## A layer: [starts at, sound, from, for (0: to its end), pitch, dB]. A sound is a path in the game
## ("res://...") or one of our files in assets/. `from` and `for` are seconds of the recording and of
## playing it.
extends RefCounted

const Wav = preload("wav.gd")


## Everything these sets ({name: [layers]}) need: sound -> AudioStream. Empty if one is missing.
static func load_all(sets: Dictionary, assets: String) -> Dictionary:
	var out := {}
	for layers in sets.values():
		for layer in layers:
			var stream := load_one(layer[1], assets)
			if stream == null:
				return {}
			out[layer[1]] = stream
	return out


static func load_one(sound: String, assets: String) -> AudioStream:
	if not sound.begins_with("res://"):
		return Wav.load_file(assets.path_join(sound))
	return load(sound) if ResourceLoader.exists(sound) else null


static func play(parent: Node, streams: Dictionary, layers: Array, volume_db: float, bus := &"Master", pitch := 1.0) -> void:
	for l in layers:
		_layer(parent, streams[l[1]], l, volume_db, bus, pitch)


static func _layer(parent: Node, stream: AudioStream, l: Array, volume_db: float, bus: StringName, pitch: float) -> void:
	if l[0] > 0.0:
		await parent.get_tree().create_timer(l[0], false).timeout
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			return
	var s := speak(parent, stream, volume_db + l[5], l[4] * pitch, bus, l[2])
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
