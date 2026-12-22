extends "res://tests/test_case.gd"

const LiquidMath = preload("res://mod/sdk/fx/liquid_math.gd")

const BOX := AABB(Vector3(-0.5, -1.0, -0.5), Vector3(1.0, 2.0, 1.0))


func _below(samples: PackedVector3Array, n: Vector3, offset: float) -> float:
	var count := 0
	for p in samples:
		if p.dot(n) <= offset + 0.0001:
			count += 1
	return float(count) / samples.size()


func test_samples_fill_the_container() -> void:
	var s := LiquidMath.container_samples(BOX, 300)
	eq(s.size(), 300, "count")
	for p in s:
		ok(BOX.grow(0.001).has_point(p), "inside the box: %s" % p)
	eq(LiquidMath.container_samples(BOX, 50), LiquidMath.container_samples(BOX, 50), "deterministic")


func test_upright_surface_sits_at_the_fill_height() -> void:
	var s := LiquidMath.container_samples(BOX)
	near(LiquidMath.surface_offset(s, Vector3.UP, 0.5), 0.0, "half full: the middle", 0.15)
	near(LiquidMath.surface_offset(s, Vector3.UP, 0.75), 0.5, "three quarters", 0.15)
	ok(LiquidMath.surface_offset(s, Vector3.UP, 0.0) < -1.0, "empty: below the bottom")
	ok(LiquidMath.surface_offset(s, Vector3.UP, 1.0) > 1.0, "full: above the top")


func test_tilting_keeps_the_amount() -> void:
	var s := LiquidMath.container_samples(BOX)
	for angle in [0.0, 0.4, 1.2, PI / 2.0, 2.5]:
		# The jar tipped by `angle` about x: "up" in its own space leans the other way.
		var n := LiquidMath.local_normal(Basis(Vector3.RIGHT, angle), Vector3.UP)
		var off := LiquidMath.surface_offset(s, n, 0.3)
		near(_below(s, n, off), 0.3, "30%% stays 30%% at %.1f rad" % angle, 0.02)


func test_a_violent_shake_doesnt_stick_at_the_limit() -> void:
	var tilt := Vector2.ZERO
	var speed := Vector2.ZERO
	for i in 60: # a second of shaking far harder than the clamp
		var r := LiquidMath.sway(tilt, speed, Vector3(5000.0 * sin(i * 0.5), 0, 0), 1.0 / 60.0)
		tilt = r[0]
		speed = r[1]
	var back_by := -1
	var side := signf(tilt.x)
	for i in 120:
		var r := LiquidMath.sway(tilt, speed, Vector3.ZERO, 1.0 / 60.0)
		tilt = r[0]
		speed = r[1]
		if back_by < 0 and signf(tilt.x) != side:
			back_by = i
	ok(back_by >= 0 and back_by < 30, "swings back within half a second of stopping (took %d frames)" % back_by)


func test_a_shove_sloshes_then_settles() -> void:
	var tilt := Vector2.ZERO
	var speed := Vector2.ZERO
	var peak := 0.0
	for i in 12: # a hard push to +x for 0.2 s
		var r := LiquidMath.sway(tilt, speed, Vector3(200, 0, 0), 1.0 / 60.0)
		tilt = r[0]
		speed = r[1]
	ok(tilt.x > 0.0, "leans toward the push (liquid piles up behind)")
	var crossed := false
	for i in 600: # then let go for 10 s
		var r := LiquidMath.sway(tilt, speed, Vector3.ZERO, 1.0 / 60.0)
		tilt = r[0]
		speed = r[1]
		peak = maxf(peak, absf(tilt.x))
		crossed = crossed or tilt.x < 0.0
	ok(crossed, "sways back past level")
	ok(peak <= 0.6 + 0.0001, "never past max tilt")
	near(tilt.length(), 0.0, "settles", 0.01)
