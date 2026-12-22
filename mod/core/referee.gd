## Turns game events into drink calls. Runs on the host only; the host sends the calls to
## everyone. Pure logic: no game nodes, so it's unit-tested (tests/test_referee.gd).
##
## Events (Dictionaries with a "type"):
##   load       {lives, blanks, round_index, final_round}
##   shot       {shooter, target, shell, sawed, saved, target_health_after, barrel}
##              (saved: Liquid Courage took the hit, so the live cost no charge)
##   item       {user, item, stolen_from, chamber, health, max_health, phone_index, phone_shell, next_socket,
##               moonshine_delta, moonshine_good, barrel}
##   pour       {user, item}: poured a drink out instead of drinking it
##   jam        {user, target}
##   round_won  {winner, health, max_health}
##   (barrel: Double Barrel only, which one it was about: core/barrels.gd)
##
## A call: {rule, title, subject, detail, drinks: [{socket, kind, count}], handout: {kind, count}}
## `detail` may contain {subject}; the HUD swaps in the player's name.
extends RefCounted

const Drinks = preload("drinks.gd")
const Rules = preload("rules.gd")
const ShellTracker = preload("shell_tracker.gd")
const BarrelTracker = preload("barrel_tracker.gd")
const Barrels = preload("barrels.gd")

const ITEM_HANDSAW := 1
const ITEM_MAGNIFIER := 2
const ITEM_JAMMER := 3
const ITEM_CIGARETTES := 4
const ITEM_BEER := 5
const ITEM_PHONE := 6
const ITEM_MOONSHINE := 7 ## ours (core/items.gd), as are 11 and 12
const ITEM_ADRENALINE := 8
const ITEM_INVERTER := 9
const ITEM_REMOTE := 10
const ITEM_LIQUID_COURAGE := 11
const ITEM_ROUND_ON_THE_HOUSE := 12

const POURED := {
	ITEM_BEER: "A PERFECTLY GOOD BEER", ITEM_MOONSHINE: "THE MOONSHINE",
	ITEM_LIQUID_COURAGE: "THEIR COURAGE", ITEM_ROUND_ON_THE_HOUSE: "EVERYONE'S ROUND",
}

## Brave Blank needs the odds of a live to be strictly above this; Hubris at or above it.
var brave_threshold := 0.5
var config: Dictionary = Rules.standard()
## Every socket at the table, eliminated players included (they're still drinking).
var players: Array[int] = []

## The odds: a ShellTracker, or a BarrelTracker with Double Barrel on.
var shells = ShellTracker.new()
var double_barrel := false
var round_index := -1
var final_round := false
var _self_blank_streak := {}
var _blood_drawn := false # this round
var _scratched := {}      # socket -> true: lost a charge this round, even if it healed since


func _init(rules: Dictionary = Rules.standard(), threshold: float = 0.5, with_double_barrel: bool = false) -> void:
	config = rules
	brave_threshold = threshold
	double_barrel = with_double_barrel
	if double_barrel:
		shells = BarrelTracker.new()


func set_players(sockets: Array) -> void:
	players.clear()
	for s in sockets:
		players.append(int(s))
	players.sort()


func handle(event: Dictionary) -> Array[Dictionary]:
	match event.get("type", ""):
		"load": return _on_load(event)
		"shot": return _on_shot(event)
		"item": return _on_item(event)
		"pour": return _on_pour(event)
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
	var both := false
	if double_barrel:
		shells.aim(int(e.get("barrel", Barrels.LEFT)))
		both = int(e.get("barrel", Barrels.LEFT)) == Barrels.BOTH
	var p: float = shells.p_live(shooter)
	var informed: bool = shells.is_informed(shooter)

	if at_self and not live:
		_self_blank_streak[shooter] = int(_self_blank_streak.get(shooter, 0)) + 1
	else:
		_self_blank_streak[shooter] = 0

	var pct := roundi(p * 100.0)
	if both and _on("both_barrels"):
		out.append(_call("both_barrels", shooter, "{subject} LET BOTH BARRELS GO.", [shooter]))

	# Two shells never make a live more likely than not, so there an even bet is a brave one.
	var brave := p > brave_threshold or (double_barrel and p >= brave_threshold)
	if at_self and not informed and not both:
		if not live and brave and _on("brave_blank"):
			out.append(_call("brave_blank", shooter, "{subject} TOOK A %d%% SHOT AT THEMSELF AND LIVED." % pct, _others(shooter)))
		elif hit and p >= brave_threshold and _on("hubris"):
			out.append(_call("hubris", shooter, "{subject} BET ON A %d%% BLANK AND LOST." % (100 - pct), [shooter]))

	# Cold Feet mirrors Brave Blank: a blank was more likely, so the brave play was yourself.
	var cold_feet := not at_self and not informed and not both and p < 1.0 - brave_threshold and _on("cold_feet")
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
	if double_barrel and int(e.get("barrel", -1)) >= 0:
		shells.aim(int(e.barrel))

	if victim >= 0 and victim != user and _on("pickpocket"):
		out.append(_call("pickpocket", victim, "{subject} GOT ROBBED.", [victim]))

	match item:
		ITEM_MAGNIFIER:
			shells.magnify(user, String(e.chamber))
		ITEM_CIGARETTES:
			if int(e.health) >= int(e.max_health) and _on("smokers_cough"):
				out.append(_call("smokers_cough", user, "{subject} SMOKED AT FULL HEALTH.", [user]))
		ITEM_BEER:
			if _on("bottoms_up"):
				out.append(_call("bottoms_up", user, "{subject} OPENED A BEER.", [user]))
			shells.advance(String(e.chamber))
		ITEM_MOONSHINE:
			if int(e.get("moonshine_delta", 0)) < 0:
				_scratched[user] = true
				_blood_drawn = true
			if _on("moonshine"):
				out.append(_call("moonshine", user, _moonshine_detail(e), [user]))
		ITEM_LIQUID_COURAGE:
			# Nobody drinks yet: the bill comes when it saves them. Tell the table it's coming.
			if _on("liquid_courage"):
				out.append(_call("liquid_courage", user, "{subject} IS FEELING BRAVE.", []))
		ITEM_ROUND_ON_THE_HOUSE:
			if _on("round_on_the_house"):
				var healed := int(e.health) < int(e.max_health)
				out.append(_call("round_on_the_house", user, "{subject} BUYS A ROUND%s." % (" AND GETS A CHARGE BACK" if healed else ""), _others(user)))
		ITEM_PHONE:
			shells.phone_call(user, int(e.get("phone_index", -1)), String(e.get("phone_shell", "")))
		ITEM_INVERTER:
			shells.invert(user)
		ITEM_REMOTE:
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


func _on_pour(e: Dictionary) -> Array[Dictionary]:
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


func _on(id: String) -> bool:
	return config.has(id) and bool(config[id].enabled)


## The count after Closing Time.
func _count(id: String) -> int:
	var c: Dictionary = config[id]
	var n := int(c.count)
	if final_round and _on("closing_time") and c.kind in [Drinks.SIP, Drinks.WATER]:
		n *= int(config.closing_time.count)
	return n


func _label(id: String) -> String:
	return Drinks.label(config[id].kind, _count(id))


func _others(socket: int) -> Array[int]:
	var out: Array[int] = []
	for s in players:
		if s != socket:
			out.append(s)
	return out


## A call where the subject names who drinks out loud (not on the tab). `detail` has a %s for
## the drinks.
func _handout(id: String, subject: int, detail: String) -> Dictionary:
	var c := _call(id, subject, detail % _label(id), [])
	c.handout = {"kind": config[id].kind, "count": _count(id)}
	return c


func _call(id: String, subject: int, detail: String, sockets: Array) -> Dictionary:
	var drinks: Array = []
	if id != "closing_time":
		for s in sockets:
			drinks.append({"socket": int(s), "kind": config[id].kind, "count": _count(id)})
	return {
		"rule": id,
		"title": Rules.INFO[id].title,
		"subject": subject,
		"detail": detail,
		"drinks": drinks,
		"handout": {},
	}
