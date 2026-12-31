## Last Call in Buckshot Roulette: turns shots and items (the events in sdk/gun/gun_adapter.gd) into
## drink calls, by what each player could know.
##
## Reads what other mutations add to those events:
##   both   Double Barrel: both barrels at once
extends "../bar/bar_referee.gd"

const Rules = preload("rulebook.gd")


func _init(rules: Dictionary = {}, tuning: Dictionary = {}, tracker = null) -> void:
	super(Rules.new(), rules, tuning, tracker)


func _on_shot(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var shooter := int(e.shooter)
	var target := int(e.target)
	var shell := String(e.shell)
	var live := shell == ShellTracker.LIVE
	var hit := _is_hit(e)
	var sawed := bool(e.get("sawed", false))
	var at_self := shooter == target
	var threshold: float = dials.brave_blank_threshold - 0.005 # 57% is 4 in 7
	var p: float = shells.p_live(shooter)
	var informed: bool = shells.is_informed(shooter)

	var pct := roundi(p * 100.0)
	if bool(e.get("both", false)) and _on("both_barrels"):
		out.append(_call("both_barrels", shooter, "{subject} LET BOTH BARRELS GO.", [shooter]))

	# The same bet, won or lost: even odds count both ways.
	if at_self and not informed and p >= threshold:
		if not live and _on("brave_blank"):
			out.append(_call("brave_blank", shooter, "{subject} TOOK A %d%% SHOT AT THEMSELF AND LIVED." % pct, _others(shooter)))
		elif hit and _on("hubris"):
			var bet := "BET ON A %d%% BLANK AND LOST" % (100 - pct) if pct < 100 else "KNEW IT WAS LIVE AND PULLED ANYWAY"
			out.append(_call("hubris", shooter, "{subject} %s." % bet, [shooter]))

	# Cold Feet mirrors Brave Blank: a blank was more likely, so the brave play was yourself.
	var cold_feet: bool = not at_self and not informed and 1.0 - p > dials.brave_blank_threshold + 0.005 and _on("cold_feet")
	if cold_feet:
		var odds := "A SURE BLANK" if pct == 0 else "A %d%% BLANK" % (100 - pct)
		out.append(_call("cold_feet", shooter, "{subject} PASSED ON %s." % odds, [shooter]))

	if sawed:
		if not live and _on("wasted_saw"):
			out.append(_call("wasted_saw", shooter, "ALL THAT SAWING FOR A BLANK, {subject}.", [shooter]))
		elif live and not at_self and _on("sawed_off"):
			out.append(_call("sawed_off", target, "{subject} TOOK A SAWED-OFF ROUND.", [target]))

	# One call per mistake: Cold Feet and Wasted Saw already cover a blank fired at someone.
	if not at_self and not live and not cold_feet and not (sawed and _on("wasted_saw")) and _on("misfire"):
		out.append(_call("misfire", shooter, "{subject} FIRED A BLANK AT SOMEONE ELSE.", [shooter]))

	out.append_array(_saved_by_courage(e))
	if hit:
		out.append_array(_hurt(target, sawed and not at_self and _on("sawed_off")))

	if hit and shells.inverted_by.has(target) and _on("self_own"):
		out.append(_call("self_own", target, "{subject} INVERTED THAT SHELL. IT WAS LIVE.", [target]))

	if _on("prophecy"):
		var seers: Array[int] = shells.phone_revealers()
		seers.erase(shooter)
		if not seers.is_empty():
			out.append(_call("prophecy", shooter, "THE PHONE SAW THIS ONE COMING, {subject}.", [shooter]))

	if _streak_after(e) == 3:
		_streak[shooter] = 0
		if _on("untouchable"):
			out.append(_handout("untouchable", shooter, "THREE BLANKS IN A ROW. {subject} HANDS OUT %s."))

	if hit and int(e.get("target_health_after", 1)) <= 0:
		out.append_array(_finished(target))
		if not at_self and _on("kill_shot"):
			out.append(_handout("kill_shot", shooter, "{subject} TOOK THE LAST CHARGE AND HANDS OUT %s."))

	shells.advance(shell)
	return out


func _on_item(e: Dictionary) -> Array[Dictionary]:
	var out := super(e)
	match int(e.item):
		GameItems.BEER:
			if _on("bottoms_up"):
				out.append(_call("bottoms_up", int(e.user), "{subject} OPENED A BEER.", [int(e.user)]))
			shells.advance(String(e.chamber))
		GameItems.REMOTE:
			var next := int(e.get("next_socket", -1))
			if next >= 0 and next != int(e.user) and _on("reversal"):
				out.append(_call("reversal", next, "{subject} WAS UP NEXT.", [next]))
	return out


func _on_jam(e: Dictionary) -> Array[Dictionary]:
	var target := int(e.target)
	if target < 0 or not _on("jammed"):
		return []
	return [_call("jammed", target, "{subject} IS JAMMED.", [target])]
