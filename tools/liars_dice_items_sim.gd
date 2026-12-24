## Liar's Dice with its items (mod/modes/liars_dice/rules/item_round.gd), next to the same game without them: how
## long a round gets, what gets used, who wins, and what it does to calling. No game needed:
##
##   .tools/godot/Godot_v4.1.1-stable_win64_console.exe --headless --path . --script res://tools/liars_dice_items_sim.gd
##     -- --rounds=1000 --style=normal (careful, reckless, mixed) --seed=1 --players=2,3,4 --tables=handout,kinds,one
##     --plans=0,1,3 (only these rows of the first table)
##
## Three tables: ways to hand them out; one kind at a time; and only one player getting them, which shows what one is worth.
## It takes one thread: run it several times at once, each with its own players or table, to be done sooner.
## The players are bots (rules/item_bot.gd), so compare the rows rather than trusting the last digit.
extends SceneTree

const Bot = preload("res://mod/modes/liars_dice/rules/item_bot.gd")
const Items = preload("res://mod/modes/liars_dice/items/catalog.gd")
const ItemRound = preload("res://mod/modes/liars_dice/rules/item_round.gd")

## As in liars_dice_sim.gd.
const SECONDS_PER_BID := 8.0
const SECONDS_PER_HAND := 20.0
## Picking it and its act (items/: 4 to 6 seconds), and thinking about what it told you.
const SECONDS_PER_ITEM := 8.0
## The briefcase, for one of them or for everyone at the same time.
const SECONDS_PER_HANDOUT := 7.0
const CHARGES := {2: 4, 3: 3, 4: 2} # mode.gd's

const NONE := {"start": 0, "every": 0, "loser": 0}
const PLANS := [
	["no items", NONE],
	["1 at the start", {"start": 1, "every": 0, "loser": 0}],
	["1 for the loser", {"start": 0, "every": 0, "loser": 1}],
	["1 at start + loser (ours)", {"start": 1, "every": 0, "loser": 1}],
	["1 every 3rd hand", {"start": 1, "every": 3, "loser": 0}],
	["1 every 2nd hand", {"start": 1, "every": 2, "loser": 0}],
	["1 every hand", {"start": 1, "every": 1, "loser": 0}],
]

var _rounds := 1000
var _style := "normal"
var _setups := [] # {title, players, plan, kinds, only (one seat, or -1), seed, line}


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_rounds = int(args.get("rounds", _rounds))
	_style = String(args.get("style", _style))
	var tables := Array(String(args.get("players", "2,3,4")).split(",")).map(func(n): return int(n))
	var wanted := String(args.get("tables", "handout,kinds,one")).split(",")
	var plans := range(PLANS.size()).filter(func(i): return not args.has("plans") or str(i) in String(args.plans).split(","))
	for players in tables if "handout" in wanted else []:
		for i in plans:
			_add("HOW THEY'RE HANDED OUT", players, PLANS[i][0], PLANS[i][1], Items.keys())
	for players in tables if "kinds" in wanted else []:
		for key in Items.keys():
			_add("ONE KIND ONLY, 1 at start + loser", players, key, ItemRound.USUAL_HANDOUT, [key])
	for players in tables if "one" in wanted else []:
		for kinds in Items.keys().map(func(k): return [k]) + [Items.keys()]:
			_add("ONE PLAYER GETS THEM, 1 at start + when they lose", players, "all three" if kinds.size() > 1 else kinds[0], ItemRound.USUAL_HANDOUT, kinds, 1)
	for i in _setups.size():
		_setups[i].seed = int(args.get("seed", 1)) * 1000 + i
		_run(i) # no threads: with them Godot 4.1 mixes up reads of the same constant Dictionary

	print("LIAR'S DICE WITH ITEMS, %d rounds each, %s players, %d s a bid, %d s a hand, %d s an item, %d s to hand them out" % [
		_rounds, _style, SECONDS_PER_BID, SECONDS_PER_HAND, SECONDS_PER_ITEM, SECONDS_PER_HANDOUT])
	print("  used: how many a round, peephole/foot/pliers. liar: hands that end with that, not spot on. right: the caller is")
	print("  first call: hands where the very first bid is called, and how often that's right; (after an item: the same if they used one first)")
	print("  comeback: the first to lose a hand still wins. wins: the seat that opens the round first; in the last table the one with items is 2nd")
	var title := ""
	for s in _setups:
		if s.title != title:
			title = s.title
			print("\n%s\n%-30s %7s %5s %9s %14s %5s %6s %12s %14s %9s  %s" % [title, "", "minutes", "hands", "bids/hand", "used", "liar", "right",
				"first call", "(after an item)", "comeback", "wins by seat"])
		print(s.line)
	quit()


func _add(title: String, players: int, name: String, plan: Dictionary, kinds: Array, only := -1) -> void:
	_setups.append({"title": title, "players": players, "name": name, "plan": plan, "kinds": kinds, "only": only, "seed": 0, "line": ""})


## One setup.
func _run(i: int) -> void:
	var s: Dictionary = _setups[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed
	var sum := {"hands": 0, "bids": 0, "calls": 0, "liar": 0, "right": 0, "comeback": 0, "seconds": 0.0,
		"first": 0, "first_right": 0, "after": 0, "after_right": 0}
	var used := {}
	for key in Items.keys():
		used[key] = 0
	var wins := []
	wins.resize(s.players)
	wins.fill(0)
	for n in _rounds:
		wins[_play(s, rng, sum, used)] += 1
	var per := float(_rounds)
	s.line = "%-30s %7.1f %5.1f %9.1f %14s %4.0f%% %5.0f%% %12s %14s %8.0f%%  %s" % [
		"%d players, %s" % [s.players, s.name], sum.seconds / 60.0 / per, sum.hands / per, sum.bids / float(sum.hands),
		"/".join(Items.keys().map(func(k): return "%.1f" % (used[k] / per))), 100.0 * sum.liar / sum.calls, 100.0 * sum.right / sum.calls,
		"%.0f%%: %.0f%%" % [100.0 * sum.first / sum.hands, 100.0 * sum.first_right / maxi(1, sum.first)],
		"(%.0f%%: %.0f%%)" % [100.0 * sum.after / sum.hands, 100.0 * sum.after_right / maxi(1, sum.after)],
		100.0 * sum.comeback / per, " ".join(wins.map(func(w): return "%.0f%%" % (100.0 * w / per)))]


## One round, by the rules the game would use. Returns who won.
func _play(s: Dictionary, rng: RandomNumberGenerator, sum: Dictionary, used: Dictionary) -> int:
	var round := ItemRound.new(range(s.players), CHARGES[s.players], {}, rng)
	round.handout = s.plan
	round.kinds = s.kinds
	var bots := range(s.players).map(func(_i): return Bot.new(_style if Bot.STYLES.has(_style) else Bot.STYLES.keys()[rng.randi_range(0, 2)], rng))
	var first_loser := -1
	while not round.is_over():
		if not round.hand_out().events.is_empty():
			if s.only >= 0:
				for other in round.items:
					if other != s.only:
						round.items[other] = []
			sum.seconds += SECONDS_PER_HANDOUT
		round.shake()
		sum.hands += 1
		sum.seconds += SECONDS_PER_HAND
		var bids := 0
		while round.is_on():
			var who := round.turn
			var pick: Dictionary = bots[who].item(round.told(who))
			var with_item := false
			if not pick.is_empty() and round.use(who, pick.item, pick.target).why == "":
				used[pick.item] += 1
				sum.seconds += SECONDS_PER_ITEM
				with_item = true
			for e in round.play(who, bots[who].move(round.told(who))).events:
				match e.type:
					"bid":
						bids += 1
						sum.bids += 1
						sum.seconds += SECONDS_PER_BID
					"call":
						sum.calls += 1
						sum.liar += int(e.call == "liar")
						sum.right += int(e.right)
						if bids == 1:
							sum.first += 1
							sum.first_right += int(e.right)
							sum.after += int(with_item)
							sum.after_right += int(with_item and e.right)
					"loss":
						if first_loser < 0:
							first_loser = e.player
	var winner: int = round.in_play()[0]
	sum.comeback += int(winner == first_loser)
	return winner
