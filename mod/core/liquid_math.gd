## The math behind sloshing liquids (game/fx/liquid.gd), kept free of game nodes so it's
## unit-tested (tests/test_liquid.gd).
##
## The liquid is never simulated. Its mesh fills the whole container and a shader cuts it off
## above a plane (the surface). This file works out where that plane goes:
##   - Level: the surface stays level with the world, tilted a little by a damped spring that
##     reacts to how the container accelerates (liquid lags behind, then sways back).
##   - Height: wherever it keeps the same amount of liquid at any tilt. The container's inside is
##     approximated by points scattered through it; the surface sits where `fill` of them are
##     below it. So tip a half-full jar on its side and the liquid runs to one side and stays half.
extends RefCounted


## Points spread evenly through a container: an upright elliptic cylinder filling `box` (the
## AABB of the liquid mesh, in the container's local space). Deterministic, so every player's
## jar behaves the same.
static func container_samples(box: AABB, count: int = 192) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var c := box.get_center()
	var rx := box.size.x * 0.5
	var rz := box.size.z * 0.5
	while out.size() < count:
		var x := rng.randf_range(-1.0, 1.0)
		var z := rng.randf_range(-1.0, 1.0)
		if x * x + z * z > 1.0:
			continue
		out.append(Vector3(c.x + x * rx, rng.randf_range(box.position.y, box.end.y), c.z + z * rz))
	return out


## The surface plane's offset along `normal` (local space) that leaves `fill` (0..1) of the
## container below it: the liquid is wherever dot(p, normal) <= offset.
static func surface_offset(samples: PackedVector3Array, normal: Vector3, fill: float) -> float:
	var d := PackedFloat32Array()
	d.resize(samples.size())
	for i in samples.size():
		d[i] = samples[i].dot(normal)
	d.sort()
	var n := d.size()
	if n == 0:
		return 0.0
	if fill <= 0.0:
		return d[0] - 1.0 # below everything: empty
	if fill >= 1.0:
		return d[n - 1] + 1.0
	var at := fill * (n - 1)
	var i := int(at)
	return lerpf(d[i], d[mini(i + 1, n - 1)], at - i)


## A world-space plane normal (pointing out of the liquid) in the container's local space. For a
## plane, the right transform is the transpose of the container's basis (holds under scale too).
static func local_normal(basis: Basis, world_normal: Vector3) -> Vector3:
	return basis.transposed() * world_normal


## One step of the sway. `tilt` is the surface's horizontal lean in world space (x, z), `speed`
## its rate of change. For the liquid, "down" is gravity minus the container's acceleration, so
## the surface wants to lean toward the acceleration (speed up to the right and the liquid piles
## up on the left). The spring gets it there late and overshoots, which is the slosh.
## Returns [tilt, speed].
static func sway(tilt: Vector2, speed: Vector2, accel: Vector3, dt: float,
		gravity: float = 150.0, stiffness: float = 250.0, damping: float = 4.5, max_tilt: float = 0.6) -> Array:
	var target := Vector2(accel.x, accel.z) / gravity
	if target.length() > max_tilt:
		target = target.normalized() * max_tilt
	speed += (stiffness * (target - tilt) - damping * speed) * dt
	tilt += speed * dt
	if tilt.length() > max_tilt:
		# Hit the limit: stop moving outward, or the speed winds up and it sticks there.
		var out := tilt.normalized()
		tilt = out * max_tilt
		speed -= out * maxf(speed.dot(out), 0.0)
	return [tilt, speed]
