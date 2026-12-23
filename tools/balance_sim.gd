## Plays thousands of made-up rounds through the mod's real referee and reports how much each
## player drinks. Run it with tools/balance.ps1 after changing what a rule costs.
##
## The players are guesses (tools/balance/), so read the result as "about this much", and compare
## presets rather than trusting the last digit.
extends SceneTree

const TABLES := {
	"buckshot": preload("res://tools/balance/buckshot.gd"),
	"buckshot+double_barrel": preload("res://tools/balance/double_barrel.gd"),
	"russian_roulette": preload("res://tools/balance/russian_roulette.gd"),
}
## The usual table.
const PLAYERS := 4


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var rounds := int(args.get("rounds", 800))
	var preset := String(args.get("preset", "standard"))
	var table = TABLES[args.get("table", "buckshot")].new()
	var charges := int(args.get("charges", table.charges()))
	table.rng.seed = int(args.get("seed", 1))

	print("%s, %s, %d rounds each, a shot or chug = %d sips, the drink for dying not counted\n" % [table.title(), preset.to_upper(), rounds, table.SIPS_PER_DRINK])
	print("SIPS PER PLAYER PER ROUND")
	print("%-36s %6s %7s %7s %7s" % ["", "mean", "median", "1 in 10", "1 in 10"])
	print("%-36s %6s %7s %7s %7s" % ["", "", "", "under", "over"])
	var main := {}
	for style in ["careful", "reckless", "normal"]:
		_report("%d players, %d charges, %s" % [PLAYERS, charges, style], table.run(preset, PLAYERS, charges, style, rounds, false), main)
	_report("  same, with Closing Time if it's on", table.run(preset, PLAYERS, charges, "normal", rounds, true))
	_report("%d players, %d charges, normal" % [PLAYERS, table.more_charges()], table.run(preset, PLAYERS, table.more_charges(), "normal", rounds, false))
	for n in [2, 3]:
		_report("%d players, %d charges, normal" % [n, charges], table.run(preset, n, charges, "normal", rounds, false))

	print("\nWHERE IT COMES FROM (%d players, %d charges, normal)" % [PLAYERS, charges])
	print("%-20s %14s %18s" % ["", "calls a round", "sips per player"])
	var ids: Array = main.by_rule.keys()
	ids.sort_custom(func(a, b): return main.by_rule[a] > main.by_rule[b])
	for id in ids:
		print("%-20s %14.2f %18.2f" % [id, main.calls[id] / float(rounds), main.by_rule[id] / float(rounds) / PLAYERS])
	print("\n%.1f loads and %.1f items used a round" % [main.loads / float(rounds), main.item_uses / float(rounds)])
	quit()


func _report(label: String, r: Dictionary, keep := {}) -> void:
	var all: Array = r.samples
	all.sort()
	var total := 0.0
	for v in all:
		total += v
	print("%-36s %6.1f %7d %7d %7d" % [label, total / all.size(), all[all.size() / 2], all[all.size() / 10], all[all.size() * 9 / 10]])
	keep.merge(r, true)
