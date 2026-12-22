## Last Call in Buckshot Roulette: turns shots and items (the events in sdk/gun/gun_adapter.gd) into
## drink calls, by what each player could know.
##
## Reads what other mutations and our own items add to those events:
##   both   Double Barrel: both barrels at once
##   saved  Liquid Courage took the hit, so the live cost no charge
##   moonshine_delta, moonshine_good
extends "../referee.gd"

const Rules = preload("rulebook.gd")
const ShellTracker = preload("../../../sdk/gun/shell_tracker.gd")
const GameItems = preload("../../../sdk/gun/game_items.gd")
const Items = preload("../bar/items.gd")

const POURED := {
	GameItems.BEER: "A PERFECTLY GOOD BEER", Items.MOONSHINE: "THE MOONSHINE",
	Items.LIQUID_COURAGE: "THEIR COURAGE", Items.ROUND_ON_THE_HOUSE: "EVERYONE'S ROUND",
}

## The odds as players can work them out: a ShellTracker, or a mutation's stand-in for one.
var shells
var round_index := -1
var _self_blank_streak := {}
var _blood_drawn := false # this round
var _scratched := {}      # socket -> true: lost a charge this round, even if it healed since


func _init(rules: Dictionary = {}, tuning: Dictionary = {}, tracker = ShellTracker.new()) -> void:
	super(Rules.new(), rules, tuning)
	shells = tracker


func handle(event: Dictionary) -> Array[Dictionary]:
	shells.look_at(event)
	match event.get("type", ""):
		"load": return _on_load(event)
		"shot": return _on_shot(event)
		"item": return _on_item(event)
		"discard": return _on_discard(event)
		"jam": return _on_jam(event)
		"round_won": return _on_round_won(event)
	return []


func _on_load(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	shells.load_shells(int(e.lives), int(e.blanks))
	var idx := int(e.get("round_index", 0))
	if idx != round_index:
		round_index = idx
		_self_blank_streak = {}
		_scratched = {}
		_blood_drawn = false
		final_round = bool(e.get("final_round", false))
		if final_round and _on("closing_time"):
			out.append(_call("closing_time", -1, "FINAL ROUND. EVERY SIP COUNTS x%d." % int(config.closing_time.count), []))
	return out


func _on_shot(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var shooter := int(e.shooter)
	var target := int(e.target)
	var shell := String(e.shell)
	var live := shell == ShellTracker.LIVE
	var saved := live and bool(e.get("saved", false))
	# A live that costs a charge. Liquid Courage's saves don't: none of the "you got hit" rules.
	var hit := live and not saved
	var sawed := bool(e.get("sawed", false))
	var at_self := shooter == target
	var threshold: float = dials.brave_blank_threshold
	var p: float = shells.p_live(shooter)
	var informed: bool = shells.is_informed(shooter)

	if at_self and not live:
		_self_blank_streak[shooter] = int(_self_blank_streak.get(shooter, 0)) + 1
	else:
		_self_blank_streak[shooter] = 0

	var pct := roundi(p * 100.0)
	if bool(e.get("both", false)) and _on("both_barrels"):
		out.append(_call("both_barrels", shooter, "{subject} LET BOTH BARRELS GO.", [shooter]))

	var brave: bool = p > threshold or (shells.EVEN_IS_BRAVE and p >= threshold)
	if at_self and not informed:
		if not live and brave and _on("brave_blank"):
			out.append(_call("brave_blank", shooter, "{subject} TOOK A %d%% SHOT AT THEMSELF AND LIVED." % pct, _others(shooter)))
		elif hit and p >= threshold and _on("hubris"):
			out.append(_call("hubris", shooter, "{subject} BET ON A %d%% BLANK AND LOST." % (100 - pct), [shooter]))

	# Cold Feet mirrors Brave Blank: a blank was more likely, so the brave play was yourself.
	var cold_feet := not at_self and not informed and p < 1.0 - threshold and _on("cold_feet")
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

	if saved and _on("liquid_courage"):
		out.append(_call("liquid_courage", shooter, "LIVE ROUND. LIQUID COURAGE KEPT {subject} STANDING.", [shooter]))

	if hit:
		_scratched[target] = true
	if hit and not _blood_drawn:
		_blood_drawn = true
		if _on("first_blood"):
			out.append(_call("first_blood", target, "{subject} LOST THE FIRST CHARGE OF THE ROUND.", [target]))

	if hit and _on("took_a_live") and not (sawed and not at_self and _on("sawed_off")):
		out.append(_call("took_a_live", target, "{subject} TOOK A LIVE ROUND.", [target]))

	if hit and shells.inverted_by.has(target) and _on("self_own"):
		out.append(_call("self_own", target, "{subject} INVERTED THAT SHELL. IT WAS LIVE.", [target]))

	if _on("prophecy"):
		var seers: Array[int] = shells.phone_revealers()
		seers.erase(shooter)
		if not seers.is_empty():
			out.append(_call("prophecy", shooter, "THE PHONE SAW THIS ONE COMING, {subject}.", [shooter]))

	if int(_self_blank_streak.get(shooter, 0)) == 3:
		_self_blank_streak[shooter] = 0
		if _on("untouchable"):
			out.append(_handout("untouchable", shooter, "THREE BLANKS IN A ROW. {subject} HANDS OUT %s."))

	if hit and int(e.get("target_health_after", 1)) <= 0:
		if _on("flatline"):
			out.append(_call("flatline", target, "{subject} IS OUT OF CHARGES.", [target]))
		if _on("last_rites"):
			out.append(_call("last_rites", target, "A TOAST TO {subject}.", _others(target)))
		if not at_self and _on("kill_shot"):
			out.append(_handout("kill_shot", shooter, "{subject} TOOK THE LAST CHARGE AND HANDS OUT %s."))

	shells.advance(shell)
	return out


func _on_item(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var user := int(e.user)
	var item := int(e.item)
	var victim := int(e.get("stolen_from", -1))

	if victim >= 0 and victim != user and _on("pickpocket"):
		out.append(_call("pickpocket", victim, "{subject} GOT ROBBED.", [victim]))

	match item:
		GameItems.MAGNIFIER:
			shells.magnify(user, String(e.chamber))
		GameItems.CIGARETTES:
			if int(e.health) >= int(e.max_health) and _on("smokers_cough"):
				out.append(_call("smokers_cough", user, "{subject} SMOKED AT FULL HEALTH.", [user]))
		GameItems.BEER:
			if _on("bottoms_up"):
				out.append(_call("bottoms_up", user, "{subject} OPENED A BEER.", [user]))
			shells.advance(String(e.chamber))
		Items.MOONSHINE:
			if int(e.get("moonshine_delta", 0)) < 0:
				_scratched[user] = true
				_blood_drawn = true
			if _on("moonshine"):
				out.append(_call("moonshine", user, _moonshine_detail(e), [user]))
		Items.LIQUID_COURAGE:
			# Nobody drinks yet: the bill comes when it saves them. Tell the table it's coming.
			if _on("liquid_courage"):
				out.append(_call("liquid_courage", user, "{subject} IS FEELING BRAVE.", []))
		Items.ROUND_ON_THE_HOUSE:
			if _on("round_on_the_house"):
				var healed := int(e.health) < int(e.max_health)
				out.append(_call("round_on_the_house", user, "{subject} BUYS A ROUND%s." % (" AND GETS A CHARGE BACK" if healed else ""), _others(user)))
		GameItems.PHONE:
			shells.phone_call(user, int(e.get("phone_index", -1)), String(e.get("phone_shell", "")))
		GameItems.INVERTER:
			shells.invert(user)
		GameItems.REMOTE:
			var next := int(e.get("next_socket", -1))
			if next >= 0 and next != user and _on("reversal"):
				out.append(_call("reversal", next, "{subject} WAS UP NEXT.", [next]))
	return out


func _moonshine_detail(e: Dictionary) -> String:
	var delta := int(e.get("moonshine_delta", 0))
	if delta > 0:
		return "GOOD BATCH. {subject} GAINS %d CHARGE%s." % [delta, "" if delta == 1 else "S"]
	if delta < 0:
		return "BAD BATCH. {subject} LOSES A CHARGE."
	if bool(e.get("moonshine_good", false)):
		return "GOOD BATCH, WASTED ON {subject}. ALREADY AT FULL HEALTH."
	return "BAD BATCH. {subject} IS TOO FAR GONE TO NOTICE."


func _on_discard(e: Dictionary) -> Array[Dictionary]:
	if not _on("pour_one_out"):
		return []
	var user := int(e.user)
	return [_call("pour_one_out", user, "{subject} POURS OUT %s." % POURED.get(int(e.item), "A DRINK"), [user])]


func _on_jam(e: Dictionary) -> Array[Dictionary]:
	var target := int(e.target)
	if target < 0 or not _on("jammed"):
		return []
	return [_call("jammed", target, "{subject} IS JAMMED.", [target])]


func _on_round_won(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var winner := int(e.winner)
	if winner < 0:
		return out
	var health := int(e.health)
	if health >= int(e.max_health) and not _scratched.has(winner) and _on("clean_sweep"):
		out.append(_call("clean_sweep", winner, "{subject} WON THE ROUND WITHOUT A SCRATCH.", _others(winner)))
	elif health == 1 and _on("by_a_thread"):
		out.append(_handout("by_a_thread", winner, "{subject} WON ON THEIR LAST CHARGE AND HANDS OUT %s."))
	return out
