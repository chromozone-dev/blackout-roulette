## Liar's Dice with what's in its briefcase, next to the same game without: how long a round gets, what gets used, who wins,
## and what it does to calling. No game needed:
##
##   .tools/godot/Godot_v4.1.1-stable_win64_console.exe --headless --path . --script res://tools/liars_dice_items_sim.gd
##     -- --rounds=1000 --style=normal (careful, reckless) --seed=1 --players=2,3,4 --tables=briefcase,kinds,one --last-call
##     --plans=0,1,3 (only these rows of the first table)
##
## Three tables: how many come out of the briefcase; one kind at a time; and only one player getting them, which shows what
## one is worth. It takes one thread: run it several times at once, each with its own players or table, to be done sooner.
## The players are bots (tools/balance/liars_dice.gd), so compare the rows rather than trusting the last digit.
extends SceneTree

const Table = preload("res://tools/balance/liars_dice.gd")
const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Own = preload("res://mod/modes/liars_dice/items/catalog.gd")
const NONE := [0, 0, 0, 0]
## As the game counts them: before the first hand, and then these four over and over.
const PLANS := [
	NONE, [0, 1, 0, 0], [0, 1, 0, 1], [1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 1], [2, 1, 1, 1],
]

var _rounds := 1000
var _style := "normal"
var _preset := Table.DRY
var _seed := 1
var _done := 0
var _title := ""


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_rounds = int(args.get("rounds", _rounds))
	_style = String(args.get("style", _style))
	_seed = int(args.get("seed", _seed))
	if args.has("last-call"):
		_preset = "standard"
	var players := Array(String(args.get("players", "2,3,4")).split(",")).map(func(n): return int(n))
	var wanted := String(args.get("tables", "briefcase,kinds,one")).split(",")
	print("LIAR'S DICE WITH ITEMS, %d rounds each, %s players, %s, %d s a bid, %d s a hand, %d s an item, %d s for the briefcase" % [
		_rounds, _style, "with Last Call" if args.has("last-call") else "without Last Call", Table.A_BID, Table.A_HAND, Table.AN_ITEM, Table.A_BRIEFCASE])
	print("  used: how many a round, peephole/foot/pliers + all the others. liar: hands that end with that, not spot on. right: the caller is")
	print("  first call: hands where the very first bid is called, and how often that's right; (after an item: the same if they used one first)")
	print("  comeback: the first to lose a charge still wins. wins: by seat; in the last table the one with items is the 2nd")
	for n in players if "briefcase" in wanted else []:
		for i in PLANS.size():
			if not args.has("plans") or str(i) in String(args.plans).split(","):
				_row("HOW MANY", n, "%s%s" % [PLANS[i], " (ours)" if PLANS[i] == Mode.NEEDS.items else ""], PLANS[i])
	for n in players if "kinds" in wanted else []:
		for id in Own.ids():
			_row("ONE KIND ONLY", n, Own.spec(id).key, Mode.NEEDS.items, [id])
	for n in players if "one" in wanted else []:
		for kinds in Own.ids().map(func(id): return [id]) + [Own.ids()]:
			_row("ONE PLAYER GETS THEM", n, "all three" if kinds.size() > 1 else Own.spec(kinds[0]).key, Mode.NEEDS.items, kinds, 1)
	quit()


func _row(title: String, players: int, name: String, plan: Array, kinds := [], only := -1) -> void:
	if title != _title:
		_title = title
		print("\n%s\n%-36s %7s %5s %9s %18s %5s %6s %12s %14s %9s  %s" % [title, "", "minutes", "hands", "bids/hand", "used", "liar", "right",
			"first call", "(after an item)", "comeback", "wins"])
	var table := Table.new()
	table.rng.seed = _seed * 1000 + _done
	_done += 1
	table.plan = plan
	table.kinds = kinds
	table.only = only
	var games := ceili(_rounds / float(table.rounds()))
	table.run(_preset, players, table.usual(players), _style, games)
	var sum := table.seen
	var per := float(games * table.rounds())
	var ours: int = Own.ids().reduce(func(n, id): return n + sum.used.get(id, 0), 0)
	print("%-36s %7.1f %5.1f %9.1f %18s %4.0f%% %5.0f%% %12s %14s %8.0f%%  %s" % [
		"%d players, %s" % [players, name], sum.seconds / 60.0 / per, sum.hands / per, sum.bids / float(sum.hands),
		"%s + %.1f" % ["/".join(Own.ids().map(func(id): return "%.1f" % (sum.used.get(id, 0) / per))), (table.item_uses - ours) / per],
		100.0 * sum.liar / sum.hands, 100.0 * sum.right / sum.hands,
		"%.0f%%: %.0f%%" % [100.0 * sum.first / sum.hands, 100.0 * sum.first_right / maxi(1, sum.first)],
		"(%.0f%%: %.0f%%)" % [100.0 * sum.after / sum.hands, 100.0 * sum.after_right / maxi(1, sum.after)],
		100.0 * sum.comeback / per, " ".join(range(players).map(func(s): return "%.0f%%" % (100.0 * sum.wins.get(s, 0) / per)))])
