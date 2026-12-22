## Loads our .glb models while the game runs: they're loose files, so the game never imported them.
extends RefCounted


## {object name: [mesh, where it stands in the model]}, or nothing if it can't be read. Looks like the
## game's own models: unfiltered textures, no metal.
static func load_parts(path: String) -> Dictionary:
	var parts := {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return {}
	var root: Node = doc.generate_scene(state)
	if root == null:
		return {}
	for n in root.find_children("*", "", true, false):
		if n is MeshInstance3D and n.mesh != null:
			parts[String(n.name)] = [n.mesh, n.position]
		elif n is ImporterMeshInstance3D and n.mesh != null:
			parts[String(n.name)] = [n.mesh.get_mesh(), n.position]
	root.free()
	for part in parts.values():
		for i in part[0].get_surface_count():
			var m = part[0].surface_get_material(i)
			if m is BaseMaterial3D:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				m.metallic = 0.0
	return parts


## Just the meshes, for a model whose objects all stand at the origin.
static func load_meshes(path: String) -> Dictionary:
	var parts := load_parts(path)
	for name in parts:
		parts[name] = parts[name][0]
	return parts
