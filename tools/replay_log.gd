## What a real game would cost by today's drink rules: puts the events in a match's log (user://blackout_roulette.log, or the
## game's own logs/) through the referee again.
##   godot --headless --path . --script res://tools/replay_log.gd -- <log> [--mode=buckshot] [--preset=standard] [--from=1 --to=9999]
## from and to are lines, for a log with more than one match in it.
extends SceneTree

const Options = preload("res://mod/mutations/last_call/options.gd")
const Tab = preload("res://mod/mutations/last_call/tab.gd")


func _init() -> void:
	var args := {"mode": "buckshot", "preset": "standard", "from": "1", "to": "9999999"}
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.trim_prefix("--").split("=")
			args[kv[0]] = kv[1]
		else:
			file = a
	var lines := FileAccess.get_file_as_string(file).split("\n")
	var folder: String = "res://mod/mutations/last_call/%s/" % args.mode
	var rules: Dictionary = Options.book(args.mode).preset(args.preset)
	var tracker: String = folder.path_join("../../../modes/%s/odds.gd" % args.mode).simplify_path()
	var referee = load(folder + "referee.gd").new(rules, {}, load(tracker).new()) if ResourceLoader.exists(tracker) else load(folder + "referee.gd").new(rules)
	var events := []
	var players := {}
	for i in range(int(args.from) - 1, mini(int(args.to), lines.size())):
		if not lines[i].begins_with("[BlackoutRoulette] event "):
			continue
		var e = JSON.parse_string(lines[i].trim_prefix("[BlackoutRoulette] event ").get_slice(" -> [", 0))
		if not e is Dictionary:
			continue
		events.append(_whole(e))
		for who in ["shooter", "target", "user", "player"]:
			if events[-1].has(who):
				players[events[-1][who]] = true
	referee.set_players(players.keys())
	var tab := Tab.new()
	var times := {}
	var handed := {}
	for e in events:
		for call in referee.handle(e):
			tab.add_call(call)
			times[call.rule] = times.get(call.rule, 0) + 1
			if not call.handout.is_empty():
				handed[call.handout.kind] = handed.get(call.handout.kind, 0) + int(call.handout.count)
	print("%d events, %s\n" % [events.size(), String(args.preset).to_upper()])
	for s in players:
		print("player %d: %s" % [s, tab.summary(s)])
	print("handed out on top: %s\n" % [handed])
	var ids: Array = times.keys()
	ids.sort_custom(func(a, b): return times[a] > times[b])
	for id in ids:
		print("%-20s %d" % [id, times[id]])
	quit()


## JSON only knows one kind of number, and keys that are words.
func _whole(value):
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(func(v): return _whole(v)) # a method of this script, so the lambda has a self
	if value is Dictionary:
		var out := {}
		for key in value:
			out[int(key) if String(key).is_valid_int() else key] = _whole(value[key])
		return out
	return value
