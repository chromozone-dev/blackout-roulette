## Loads a 16-bit PCM .wav from disk at runtime. The game only plays sounds its editor imported,
## and Godot 4.1 has no loader of its own for loose files.
extends RefCounted


## null if the file isn't there or isn't 16-bit PCM.
static func load_file(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return parse(f.get_buffer(f.get_length()))


static func parse(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var stream := AudioStreamWAV.new()
	var known := false
	var at := 12
	while at + 8 <= bytes.size():
		var chunk := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		var body := at + 8
		if body + size > bytes.size():
			return null
		if chunk == "fmt " and size >= 16:
			var channels := bytes.decode_u16(body + 2)
			if bytes.decode_u16(body) != 1 or bytes.decode_u16(body + 14) != 16 or not channels in [1, 2]:
				return null
			stream.format = AudioStreamWAV.FORMAT_16_BITS
			stream.stereo = channels == 2
			stream.mix_rate = bytes.decode_u32(body + 4)
			known = true
		elif chunk == "data":
			if not known:
				return null
			stream.data = bytes.slice(body, body + size)
			return stream
		at = body + size + size % 2
	return null
