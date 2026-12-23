## Plays thousands of made-up rounds of Liar's Dice to see how it should be set up: how long a round takes, who's
## right, and whether it's fair. No game needed:
##
##   .tools/godot/Godot_v4.1.1-stable_win64_console.exe --headless --path . --script res://tools/liars_dice_sim.gd
##     -- --rounds=600 --style=normal (careful, reckless, mixed) --spot-on=others (off, back) --cost=charge,die,both --charges=2,3,4 --seed=1
##
## The players are bots (mod/modes/liars_dice/rules/bot.gd), so read it as "about this much", and compare the
## setups rather than trusting the last digit.
extends SceneTree

const Bot = preload("res://mod/modes/liars_dice/rules/bot.gd")
const Round = preload("res://mod/modes/liars_dice/rules/round.gd")
const Stakes = preload("res://mod/modes/liars_dice/rules/stakes.gd")

## A guess at how long things take online.
const SECONDS_PER_BID := 8.0
const SECONDS_PER_HAND := 20.0 # shaking and showing
## Rounds of these take so long that a quarter as many has to do.
const FEWER := {Stakes.DIE: 4}
## At once: it's done within a minute, and the computer stays usable.
const THREADS := 4
## About as long as a round of Buckshot Roulette, in minutes.
const RIGHT_LENGTH := [5.0, 10.0]
const TITLES := {
	Stakes.CHARGE: "A CHARGE A HAND, always five dice",
	Stakes.DIE: "A DIE A HAND, and a charge for your last one",
	Stakes.BOTH: "A CHARGE AND A DIE A HAND",
}

var _setups := [] # what to play, and what came out: [players, charges, rules, style, rounds, seed, line]


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var rounds := int(args.get("rounds", 600))
	var style := String(args.get("style", "normal"))
	var spot_on := String(args.get("spot-on", Stakes.USUAL.spot_on))
	var charges := String(args.get("charges", "2,3,4")).split(",")
	for cost in String(args.get("cost", ",".join(Stakes.COSTS))).split(","):
		for players in [2, 3, 4]:
			for c in charges:
				_setups.append([players, int(c), {"cost": cost, "spot_on": spot_on}, style,
					_fewer(rounds, cost), int(args.get("seed", 1)) * 1000 + _setups.size(), ""])
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_run, _setups.size(), THREADS))

	print("LIAR'S DICE, %d rounds each (%d for a die a hand), %s players, spot on: %s, %d s a bid and %d s a hand" % [
		rounds, _fewer(rounds, Stakes.DIE), style, spot_on, SECONDS_PER_BID, SECONDS_PER_HAND])
	print("  minutes: the average, and what 1 round in 10 stays under and over. * = %d to %d on average" % RIGHT_LENGTH)
	print("  right: how often the caller is. sits out: how much of the round the first one out only watches")
	print("  wins by seat: the one who opens the round first. comeback: how often the first to lose a hand still wins")
	for i in _setups.size():
		if i % (charges.size() * 3) == 0:
			print("\n%s" % TITLES[_setups[i][2].cost])
			print("%-22s %6s %9s %6s %8s %12s %6s %9s %9s  %s" % [
				"", "hands", "bids/hand", "bids", "minutes", "", "right", "sits out", "comeback", "wins by seat"])
		print(_setups[i][6])
	quit()


static func _fewer(rounds: int, cost: String) -> int:
	return maxi(rounds / int(FEWER.get(cost, 1)), 10)


## One setup. Each has dice of its own, so the answer is the same whichever is done first.
func _run(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _setups[i][5]
	_setups[i][6] = _line(_setups[i][0], _setups[i][1], _setups[i][2], _setups[i][3], _setups[i][4], rng)


func _line(players: int, charges: int, rules: Dictionary, style: String, rounds: int, rng: RandomNumberGenerator) -> String:
	var sum := {"hands": 0, "bids": 0, "calls": 0, "right": 0, "comeback": 0, "sits_out": 0.0}
	var minutes := []
	var wins := []
	wins.resize(players)
	wins.fill(0)
	for i in rounds:
		var r := _play(players, charges, rules, style, rng)
		for k in sum:
			sum[k] += r[k]
		minutes.append(r.minutes)
		wins[r.winner] += 1
	minutes.sort()
	var mean: float = minutes.reduce(func(a, b): return a + b) / rounds
	return "%-22s %6.1f %9.1f %6.0f %7.1f%s %12s %5.0f%% %8.0f%% %8.0f%%  %s" % [
		"%d players, %d charges" % [players, charges], sum.hands / float(rounds), sum.bids / float(sum.hands),
		sum.bids / float(rounds), mean, "*" if mean >= RIGHT_LENGTH[0] and mean <= RIGHT_LENGTH[1] else " ",
		"(%.1f-%.1f)" % [minutes[rounds / 10], minutes[rounds * 9 / 10]],
		100.0 * sum.right / sum.calls, 100.0 * sum.sits_out / rounds, 100.0 * sum.comeback / rounds,
		" ".join(wins.map(func(w): return "%.0f%%" % (100.0 * w / rounds)))]


## One round, by the rules the game will use.
func _play(players: int, charges: int, rules: Dictionary, style: String, rng: RandomNumberGenerator) -> Dictionary:
	var round := Round.new(range(players), charges, rules, rng)
	var bots := range(players).map(func(_s): return Bot.new(_style(style, rng), rng))
	var out := {"hands": 0, "bids": 0, "calls": 0, "right": 0, "comeback": 0}
	var seconds := 0.0
	var first_out := -1.0
	var first_loser := -1
	while not round.is_over():
		round.shake()
		out.hands += 1
		seconds += SECONDS_PER_HAND
		while round.is_on():
			for e in round.play(round.turn, bots[round.turn].move(round.told(round.turn))).events:
				match e.type:
					"bid":
						out.bids += 1
						seconds += SECONDS_PER_BID
					"call":
						out.calls += 1
						out.right += int(e.right)
					"loss":
						if first_loser < 0:
							first_loser = e.player
						if e.out and first_out < 0.0:
							first_out = seconds
					"round_won":
						out["winner"] = e.winner
	out.comeback = int(first_loser == out.winner)
	out["minutes"] = seconds / 60.0
	out["sits_out"] = 1.0 - first_out / seconds
	return out


func _style(style: String, rng: RandomNumberGenerator) -> String:
	return style if Bot.STYLES.has(style) else Bot.STYLES.keys()[rng.randi_range(0, Bot.STYLES.size() - 1)]
