## Plays hundreds of made-up games through the mod's real referee and reports how much each
## player drinks. Run it with tools/balance.ps1 after changing what a rule costs.
##
## A game is what people sit down for: three rounds, unless the gamemode's table says otherwise. The players
## are guesses (tools/balance/), so read the result as "about this much", and compare presets rather
## than trusting the last digit.
extends SceneTree

const TABLES := {
	"buckshot": preload("res://tools/balance/buckshot.gd"),
	"buckshot+double_barrel": preload("res://tools/balance/double_barrel.gd"),
	"russian_roulette": preload("res://tools/balance/russian_roulette.gd"),
	"liars_dice": preload("res://tools/balance/liars_dice.gd"),
	"liars_deck": preload("res://tools/balance/liars_deck.gd"),
}
## The usual table.
const PLAYERS := 4


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var games := int(args.get("games", 250))
	var preset := String(args.get("preset", "standard"))
	var table = TABLES[args.get("table", "buckshot")].new()
	var charges := int(args.get("charges", table.charges()))
	table.rng.seed = int(args.get("seed", 1))

	print("%s, %s, %d games of %d, a chug = %d sips\n" % [table.title(), preset.to_upper(), games, table.rounds(), table.SIPS_PER_DRINK])
	print("PER PLAYER PER GAME")
	print("%-32s %27s   %s" % ["", "------- sips ------------", "---- shots ----"])
	print("%-32s %6s %6s %6s %6s   %6s %8s" % ["", "mean", "median", "low", "high", "mean", "high"])
	var main: Dictionary = table.run(preset, PLAYERS, charges, "normal", games)
	_report("%d players, %d charges" % [PLAYERS, charges], main)
	if not args.has("short"):
		for style in ["careful", "reckless"]:
			_report("  same, %s" % style, table.run(preset, PLAYERS, charges, style, games))
		if table.more_charges() != table.charges():
			_report("%d players, %d charges" % [PLAYERS, table.more_charges()], table.run(preset, PLAYERS, table.more_charges(), "normal", games))
		for n in [2, 3]:
			var theirs: int = charges if args.has("charges") else table.usual(n)
			_report("%d players, %d charges" % [n, theirs], table.run(preset, n, theirs, "normal", games))
	print("(low, high: one player in ten has less, or more)")

	print("\nWHERE IT COMES FROM (%d players, %d charges)" % [PLAYERS, charges])
	print("%-20s %14s %16s %16s" % ["", "calls a game", "sips per player", "shots per player"])
	var ids: Array = main.by_rule.keys()
	var weight := func(id): return main.by_rule[id][0] + main.by_rule[id][1] * table.SIPS_PER_DRINK
	ids.sort_custom(func(a, b): return weight.call(a) > weight.call(b))
	for id in ids:
		print("%-20s %14.2f %16.2f %16.2f" % [id, main.calls[id] / float(games), main.by_rule[id][0] / float(games) / PLAYERS, main.by_rule[id][1] / float(games) / PLAYERS])
	print("\n" + main.tempo)
	quit()


func _report(label: String, r: Dictionary) -> void:
	r.sips.sort()
	r.shots.sort()
	var n: int = r.sips.size()
	var mean := func(of: Array) -> float: return of.reduce(func(a, b): return a + b, 0) / float(n)
	print("%-32s %6.1f %6d %6d %6d   %6.1f %8d" % [label, mean.call(r.sips), r.sips[n / 2], r.sips[n / 10], r.sips[n * 9 / 10], mean.call(r.shots), r.shots[n * 9 / 10]])
