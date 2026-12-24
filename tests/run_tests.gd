## Runs every tests/test_*.gd. Use tools/test.ps1, or:
##   godot --headless --path <repo> --script res://tests/run_tests.gd
## With "-- --part=2/4" only every fourth file, starting at the second: four of those at the same time are quicker.
extends SceneTree


func _initialize() -> void:
	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			var part := arg.trim_prefix("--part=").split("/")
			files = files.filter(func(f): return files.find(f) % int(part[1]) == int(part[0]) - 1)
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate(): # it doesn't parse, or something it needs doesn't
			total += 1
			failed += 1
			print("  FAIL %s didn't compile" % f)
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			total += 1
			var t = script.new()
			await t.call(name)
			if t.failures.is_empty():
				print("  ok   %s :: %s" % [f, name])
			else:
				failed += 1
				print("  FAIL %s :: %s" % [f, name])
				for msg in t.failures:
					print("         " + msg)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
