## Plays thousands of made-up rounds of Liar's Deck: how long one takes, how often a call is right, how they end. No game
## needed:
##
##   .tools/godot/Godot_v4.1.1-stable_win64_console.exe --headless --path . --script res://tools/liars_deck_sim.gd
##     -- --rounds=1000 --style=mixed (careful, normal, reckless) --charges=1,2 --seed=1
##
## The players are bots (mod/modes/liars_deck/rules/bot.gd), so read it as "about this much".
extends SceneTree

const Bot = preload("res://mod/modes/liars_deck/rules/bot.gd")
const Hand = preload("res://mod/modes/liars_deck/rules/hand.gd")
const Round = preload("res://mod/modes/liars_deck/rules/round.gd")

## A guess at how long things take online.
const SECONDS_PER_TURN := 8.0
const SECONDS_PER_HAND := 20.0 # dealing, turning over, and the shot
const SECONDS_TO_AIM := 6.0


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var rounds := int(args.get("rounds", 1000))
	var style := String(args.get("style", "mixed"))
	print("LIAR'S DECK, %d rounds each, %s players, %d s a turn and %d s a hand" % [rounds, style, SECONDS_PER_TURN, SECONDS_PER_HAND])
	print("%-22s %6s %10s %8s %13s %7s %7s %7s %7s %9s %8s" % ["", "hands", "turns/hand", "minutes", "", "lies", "true", "master", "chaos", "sits out", "nobody"])
	for players in [2, 3, 4]:
		for charges in String(args.get("charges", "1,2")).split(","):
			var rng := RandomNumberGenerator.new()
			rng.seed = int(args.get("seed", 1))
			print(_line(players, int(charges), style, rounds, rng))
	quit()


func _line(players: int, charges: int, style: String, rounds: int, rng: RandomNumberGenerator) -> String:
	var sum := {"hands": 0, "turns": 0, Hand.LIE: 0, Hand.TRUE: 0, Hand.MASTER: 0, Hand.CHAOS: 0, "sits_out": 0.0, "nobody": 0}
	var minutes := []
	for i in rounds:
		var r := _play(players, charges, style, rng)
		for k in sum:
			sum[k] += r[k]
		minutes.append(r.minutes)
	minutes.sort()
	var calls := float(sum[Hand.LIE] + sum[Hand.TRUE] + sum[Hand.MASTER] + sum[Hand.CHAOS])
	return "%-22s %6.1f %10.1f %8.1f %13s %6.0f%% %6.0f%% %6.0f%% %6.0f%% %8.0f%% %7.1f%%" % [
		"%d players, %d charge%s" % [players, charges, "" if charges == 1 else "s"], sum.hands / float(rounds), sum.turns / float(sum.hands),
		minutes.reduce(func(a, b): return a + b) / rounds, "(%.1f-%.1f)" % [minutes[rounds / 10], minutes[rounds * 9 / 10]],
		100 * sum[Hand.LIE] / calls, 100 * sum[Hand.TRUE] / calls, 100 * sum[Hand.MASTER] / calls, 100 * sum[Hand.CHAOS] / calls,
		100.0 * sum.sits_out / rounds, 100.0 * sum.nobody / rounds]


## One round, by the rules the game uses.
func _play(players: int, charges: int, style: String, rng: RandomNumberGenerator) -> Dictionary:
	var round := Round.new(range(players), charges, rng)
	var bots := range(players).map(func(_s): return Bot.new(style if Bot.STYLES.has(style) else Bot.STYLES.keys()[rng.randi_range(0, 2)], rng))
	var out := {"hands": 0, "turns": 0, Hand.LIE: 0, Hand.TRUE: 0, Hand.MASTER: 0, Hand.CHAOS: 0, "nobody": 0}
	var seconds := 0.0
	var first_out := -1.0
	while not round.is_over():
		round.deal()
		out.hands += 1
		seconds += SECONDS_PER_HAND
		while round.is_on():
			var events: Array
			if not round.aiming.is_empty():
				var s: int = round.aiming[0]
				events = round.play(s, bots[s].move(round.told(s))).events
			else:
				out.turns += 1
				seconds += SECONDS_PER_TURN
				events = round.play(round.turn, bots[round.turn].move(round.told(round.turn))).events
			for e in events:
				if e.type == "call":
					out[e.verdict] += 1
					if e.aiming:
						seconds += SECONDS_TO_AIM
					else:
						round.pull(e.shooters[0])
		if first_out < 0.0 and round.in_play().size() < players:
			first_out = seconds
	out.nobody = int(round.in_play().is_empty())
	out["minutes"] = seconds / 60.0
	out["sits_out"] = 1.0 - first_out / seconds
	return out
