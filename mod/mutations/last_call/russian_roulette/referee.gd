## Last Call in Russian Roulette. Nobody chooses who to shoot, so the calls are about luck, nerve and
## what someone knew. The events are in sdk/gun/gun_adapter.gd.
extends "../bar/bar_referee.gd"

const Rules = preload("rulebook.gd")
const Pot = preload("pot.gd")

## Clicks in a row: a whole cylinder's worth.
const UNTOUCHABLE := 6

var pot := Pot.new()


func _init(rules: Dictionary = {}, tuning: Dictionary = {}, tracker = null) -> void:
	super(Rules.new(), rules, tuning, tracker)


func _on_load(e: Dictionary) -> Array[Dictionary]:
	pot.hear(e, config)
	return super(e)


func _on_shot(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var shooter := int(e.shooter)
	var live: bool = e.shell == ShellTracker.LIVE
	var hit := _is_hit(e)
	var p: float = shells.p_live(shooter)

	if live:
		if shells.spent == 0 and shells.inverted_by.is_empty() and _on("short_straw"):
			out.append(_handout("short_straw", shooter, "FIRST PULL. {subject} HANDS OUT %s."))
		if pot.clicks > 0 and _on(Pot.RULE):
			var call := _call(Pot.RULE, shooter, "%d CLICK%s, AND {subject} GETS THE BANG." % [pot.clicks, "" if pot.clicks == 1 else "S"], [shooter])
			call.drinks[0].count = pot.count(config[Pot.RULE])
			out.append(call)
	elif not shells.is_informed(shooter) and p > dials.brave_blank_threshold - 0.005 and _on("brave_blank"):
		out.append(_call("brave_blank", shooter, "{subject} PULLED AT %d%% AND LIVED." % roundi(p * 100.0), _others(shooter)))

	out.append_array(_saved_by_courage(e))
	if hit:
		out.append_array(_hurt(shooter, pot.clicks > 0 and _on(Pot.RULE)))
	if hit and shells.inverted_by.has(shooter) and _on("self_own"):
		out.append(_call("self_own", shooter, "{subject} INVERTED THAT CHAMBER. IT WAS LIVE.", [shooter]))
	if live and _on("silent_witness"):
		var knew: Array = shells.known.keys().filter(func(s): return s != shooter and shells.known[s] == ShellTracker.LIVE)
		if not knew.is_empty():
			out.append(_call("silent_witness", shooter, "SOMEONE KNEW WHAT {subject} WAS IN FOR.", knew))

	if _streak_after(e) == UNTOUCHABLE:
		_streak[shooter] = 0
		if _on("untouchable"):
			out.append(_handout("untouchable", shooter, "SIX CLICKS IN A ROW. {subject} HANDS OUT %s."))

	if hit and int(e.get("target_health_after", 1)) <= 0:
		out.append_array(_finished(shooter))

	pot.hear(e, config)
	shells.advance(e.shell)
	return out


func _on_item(e: Dictionary) -> Array[Dictionary]:
	var out := super(e)
	if int(e.item) == GameItems.REMOTE:
		var back := int(e.get("next_after", -1))
		if back >= 0 and back != int(e.user) and back != int(e.get("next_socket", -1)) and _on("reversal"):
			out.append(_call("reversal", back, "IT'S COMING BACK TO {subject}.", [back]))
	return out
