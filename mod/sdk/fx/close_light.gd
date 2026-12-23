## The game hardly lights what's right in front of you, so this brings its own light. Only things on OURS get any of it.
extends RefCounted

const OURS := 1 << 19
## [place, colour, energy], for something about three units big with you at its +Z.
const LIGHTS := [
	[Vector3(0.6, 3.0, 2.0), Color(1.0, 0.86, 0.7), 1.0],
	[Vector3(0.5, 1.2, 4.6), Color(1.0, 0.88, 0.8), 0.9], # from next to your eyes
	[Vector3(-2.6, 1.2, -2.4), Color(0.8, 0.85, 1.0), 0.6],
]


## They stay with it.
static func shine_on(thing: Node3D, energy := 1.0) -> Array:
	var out := []
	for l in LIGHTS:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.light_energy = l[2] * energy
		light.omni_range = 12.0
		light.omni_attenuation = 0.5
		light.light_cull_mask = OURS
		thing.add_child(light)
		out.append(light)
	return out
