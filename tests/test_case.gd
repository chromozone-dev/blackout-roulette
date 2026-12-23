## Base for test files. Methods named test_* run in order; each gets a fresh instance. One that has to see something
## laid out can `await frames(2)`.
extends RefCounted

var failures: Array[String] = []


## The scene tree, for a test that has to put something in it.
static func tree() -> SceneTree:
	return Engine.get_main_loop()


static func frames(n: int) -> void:
	for i in n:
		await tree().process_frame


func eq(actual, expected, what: String = "") -> void:
	if typeof(actual) != typeof(expected) and not (_is_num(actual) and _is_num(expected)):
		failures.append("%s: expected %s (type %d), got %s (type %d)" % [what, var_to_str(expected), typeof(expected), var_to_str(actual), typeof(actual)])
	elif actual != expected:
		failures.append("%s: expected %s, got %s" % [what, var_to_str(expected), var_to_str(actual)])


func near(actual: float, expected: float, what: String = "", tolerance: float = 0.0001) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s: expected %.4f, got %.4f" % [what, expected, actual])


func ok(cond: bool, what: String = "") -> void:
	if not cond:
		failures.append("%s: expected true" % what)


## The rule ids in a list of calls, in order.
func rules_of(calls: Array) -> Array:
	return calls.map(func(c): return c.rule)


## The call for one rule, or {}.
func find(calls: Array, rule: String) -> Dictionary:
	for c in calls:
		if c.rule == rule:
			return c
	return {}


## socket -> "kind:count" for one call.
func drinks_of(call: Dictionary) -> Dictionary:
	var out := {}
	for d in call.get("drinks", []):
		out[int(d.socket)] = "%s:%d" % [d.kind, d.count]
	return out


static func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
