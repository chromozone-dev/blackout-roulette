## A short fingerprint of the mod's own files. The version alone can't tell a release from a
## later build made before the next version bump, and mixing those breaks a match.
extends RefCounted

const KINDS := ["gd", "glb", "wav"]


static func fingerprint(dir: String) -> String:
	var paths := _files(dir, "")
	paths.sort()
	var all := HashingContext.new()
	all.start(HashingContext.HASH_SHA256)
	for path in paths:
		var bytes := FileAccess.get_file_as_bytes(dir.path_join(path))
		if path.ends_with(".gd"): # line endings differ between a git checkout and a release zip
			bytes = bytes.get_string_from_utf8().replace("\r", "").to_utf8_buffer()
		all.update(path.to_utf8_buffer())
		if not bytes.is_empty():
			all.update(bytes)
	return all.finish().hex_encode().left(8)


static func _files(dir: String, below: String) -> Array[String]:
	var out: Array[String] = []
	var here := dir.path_join(below) if below != "" else dir
	for f in DirAccess.get_files_at(here):
		if f.get_extension() in KINDS:
			out.append(below.path_join(f) if below != "" else f)
	for d in DirAccess.get_directories_at(here):
		out.append_array(_files(dir, below.path_join(d) if below != "" else d))
	return out
