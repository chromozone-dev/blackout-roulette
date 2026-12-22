## Moves an object through poses: [[seconds, position, where its front (-Z) points, which way is up]].
extends RefCounted


static func at(keys: Array, t: float) -> Transform3D:
	if t <= keys[0][0]:
		return of(keys[0])
	for i in range(1, keys.size()):
		if t < keys[i][0]:
			var x := smoothstep(keys[i - 1][0], keys[i][0], t)
			return of(keys[i - 1]).interpolate_with(of(keys[i]), x)
	return of(keys[-1])


static func of(key: Array) -> Transform3D:
	return Transform3D(Basis.looking_at(key[2], key[3]), key[1])
