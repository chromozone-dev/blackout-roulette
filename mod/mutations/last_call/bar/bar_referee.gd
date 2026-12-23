## Calls the rules that are the same at any table with the gun and its items (bar_rulebook.gd), from the
## events in sdk/gun/gun_adapter.gd and by what each player could know. A gamemode's referee extends this
## with _on_shot(), and with what its own rules need.
##
## Reads what our own items add to those events:
##   saved  Liquid Courage took the hit, so the live cost no charge
##   moonshine_delta, moonshine_good
extends "../referee.gd"

const ShellTracker = preload("../../../sdk/gun/shell_tracker.gd")
const GameItems = preload("../../../sdk/gun/game_items.gd")
const Items = preload("items.gd")

const POURED := {
	GameItems.BEER: "A PERFECTLY GOOD BEER", Items.MOONSHINE: "THE MOONSHINE",
	Items.LIQUID_COURAGE: "THEIR COURAGE", Items.ROUND_ON_THE_HOUSE: "EVERYONE'S ROUND",
}

## The odds as players can work them out: a ShellTracker, or a stand-in for one.
var shells
var _streak := {} # socket -> how many blanks in a row they've had at themself


func _init(rulebook: Rulebook, rules: Dictionary = {}, tuning: Dictionary = {}, tracker = null) -> void:
	super(rulebook, rules, tuning)
	shells = tracker if tracker != null else ShellTracker.new()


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


func _on_shot(_e: Dictionary) -> Array[Dictionary]:
	return []


func _on_jam(_e: Dictionary) -> Array[Dictionary]:
	return []


func _on_load(e: Dictionary) -> Array[Dictionary]:
	shells.load_shells(int(e.lives), int(e.blanks))
	return _on_round(e)


func _on_new_round() -> void:
	super()
	_streak = {}


func _on_item(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var user := int(e.user)
	var victim := int(e.get("stolen_from", -1))

	if victim >= 0 and victim != user and _on("pickpocket"):
		out.append(_call("pickpocket", victim, "{subject} GOT ROBBED.", [victim]))

	match int(e.item):
		GameItems.MAGNIFIER:
			shells.magnify(user, String(e.chamber))
		GameItems.CIGARETTES:
			if int(e.health) >= int(e.max_health) and _on("smokers_cough"):
				out.append(_call("smokers_cough", user, "{subject} SMOKED AT FULL HEALTH.", [user]))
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


# --- For _on_shot() ------------------------------------------------------------------------------------

## A live went off. Did it cost a charge? Liquid Courage's saves don't: none of the "you got hit" rules.
func _is_hit(e: Dictionary) -> bool:
	return e.shell == ShellTracker.LIVE and not bool(e.get("saved", false))


## How many blanks in a row they've had at themself now, this shot included.
func _streak_after(e: Dictionary) -> int:
	var shooter := int(e.shooter)
	var lucky: bool = shooter == int(e.target) and e.shell != ShellTracker.LIVE
	_streak[shooter] = int(_streak.get(shooter, 0)) + 1 if lucky else 0
	return _streak[shooter]


func _saved_by_courage(e: Dictionary) -> Array[Dictionary]:
	if e.shell != ShellTracker.LIVE or _is_hit(e) or not _on("liquid_courage"):
		return []
	return [_call("liquid_courage", int(e.shooter), "LIVE ROUND. LIQUID COURAGE KEPT {subject} STANDING.", [int(e.shooter)])]
