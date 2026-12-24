## A gamemode played with the gun: loads, shots and items at the game's own table. Turns what the
## hooks (sdk/hooks) see into events, and passes them to the mutations in play (gun_adapter.gd).
## Extend it to change the game itself; its own version of a method runs before the mutations'.
extends "../gamemode.gd"

const GunAdapter = preload("gun_adapter.gd")
const ShellTracker = preload("shell_tracker.gd")
const Discard = preload("discard.gd")
const GameItems = preload("game_items.gd")
const ItemInstaller = preload("items/installer.gd")
const Roster = preload("../roster.gd")

var discard := Discard.new() # host: the one being answered
var loads := 0
## Game seconds, loads, shots and items since the round began (for the log).
var pace := {"seconds": 0.0, "loads": 0, "shots": 0, "items": 0}
var picker = null # sdk/gun/items/picker.gd, while you're the one picking
var _round := -1
var _handed := {} # host: item id -> how many players took from the briefcase this round
var _installed: Array = [] # keys of the new items this machine can show


# --- Setting up ----------------------------------------------------------------------------------------

func leave() -> void:
	_deal([])


func tune(customization: Dictionary, recommended: bool) -> Dictionary:
	return fill_settings(customization, [needs()] + playing().map(func(a): return a.needs()), recommended)


## The game's match customization with these needs (gun_adapter.gd) filled in, as a copy. -1 is the
## game's "random", which is what every setting is until the host changes it.
static func fill_settings(customization: Dictionary, needs: Array, recommended: bool) -> Dictionary:
	var out := customization.duplicate(true)
	for need in needs:
		for round_props in out.get("round_property_array", []):
			for ip in round_props.get("item_properties", []):
				if int(ip.item_id) in need.get("without", []):
					ip.is_ingame = false
			if not recommended:
				continue
			if need.has("charges") and int(round_props.get("starting_health", -1)) == -1:
				round_props.starting_health = int(need.charges)
			for shell_load in round_props.get("shell_load_properties", []) if need.has("items") else []:
				if int(shell_load.get("number_of_items", -1)) == -1:
					shell_load.number_of_items = int(need.items[int(shell_load.sequence_index) % 4])
	return out


## How long the game's lists by item id have to be. In play or not: it makes them before anyone knows what is.
func item_slots() -> int:
	return ItemInstaller.slots(session.makers())


## Host: the game just made a new load.
func shape_load(game_state) -> void:
	if not session.is_host():
		return
	for a in playing():
		a.shape_load(game_state.MAIN_active_sequence_dict, game_state.MAIN_active_sequence_dict_send)


## Every machine, right after load_started(). True: this gamemode sees to it, and the game doesn't show the shells
## or give anyone a turn.
func deal() -> bool:
	return false


## Do players pick who to shoot? If not, the host fires for them (the game's "shoot user" packet).
func aims() -> bool:
	return true


## Who this player may shoot.
func targets(_shooter: int, alive: Array) -> Array:
	return alive


## Host: a turn is about to end. `passing`: the next player is up, or else the same one again.
## `empty`: time for a new load. Returns both as they should be.
func turn_over(_from: int, passing: bool, empty: bool) -> Dictionary:
	return {"passing": passing, "empty": empty}


## Who has the gun after `from`; `usual`: who the game says.
func next_up(_from: int, usual: int) -> int:
	return usual


## The gun goes to `socket` now. The same player again, sometimes.
func turn_started(_socket: int) -> void:
	pass


## Some items ask who they're for (`picks` in sdk/gun/items/act_item.gd). Who has to answer now, or -1.
func picking() -> int:
	return -1


## Host: their answer.
func pick(_socket: int, _who: int) -> void:
	pass


## Theirs comes from sdk/gun/items/picker.gd. Extend it if you ask the host for more.
func asked(socket: int, about: String, payload: Dictionary) -> void:
	if about == "pick" and payload.get("who") is int:
		pick(socket, payload.who)
	else:
		super(socket, about, payload)


## The odds, as players can work them out, for a mutation that needs them.
func make_tracker():
	for a in playing():
		var t = a.make_tracker()
		if t != null:
			return t
	return ShellTracker.new()


## Host: the shells in the gun, the next one first. The game's own array.
func shell_queue() -> Array:
	var gs = session.table.game_state()
	return gs.MAIN_active_sequence_dict.get("sequence_in_shotgun", []) if gs != null and gs.MAIN_active_sequence_dict is Dictionary else []


func tick(delta: float) -> void:
	pace.seconds += delta
	super(delta)


# --- Packets. Getting rid of an item isn't using it: mutations never see those. ----------------------------

func mark_request(packet: Dictionary) -> void:
	if not Discard.is_discard(packet):
		super(packet)


func begin_request(packet: Dictionary) -> bool:
	if not Discard.is_request(packet):
		return super(packet)
	if session.is_host():
		if not discard.begin(packet, discardable()):
			session.log_line("refused to get rid of an item: %s" % packet)
			return false
	return true


func end_request(packet: Dictionary) -> void:
	discard.end()
	super(packet)


func stamp(packet: Dictionary) -> void:
	if not session.is_host():
		return
	if discard.stamp(packet):
		# A beer that isn't drunk racks no shell, so it can't end the turn by emptying the gun. Ask
		# again as for an item that never does (a turn that's out of time still ends).
		var gs = session.table.game_state()
		packet.ending_turn_after_item_use = gs.CheckIfEndingTurnAfterItemUse(GameItems.MEDICINE, int(packet.socket_number))
	elif not Discard.is_discard(packet):
		super(packet)


# --- Items -------------------------------------------------------------------------------------------------

## What this gamemode brings itself (new_items()), by id; use_item() is told when one's used.
func own_items() -> Array:
	return get_script().new_items().map(func(spec): return int(spec.id))


func prepare() -> void:
	if not own_items().is_empty():
		_installed = await ItemInstaller.of(session).installed()


func report() -> Dictionary:
	return {"items": _installed}


## Host: they go in the briefcase once everyone's computer has them.
func on_roster() -> void:
	var theirs := {}
	var said: Dictionary = session.reports(session.GAMEMODE)
	for id in said:
		theirs[id] = said[id].get("items", []) if said[id].get("items", []) is Array else []
	_deal(Roster.shared(_installed, theirs))


## Of its own ones: these, by key, and no others.
func _deal(keys: Array) -> void:
	var gs = session.table.game_state()
	if gs == null or not session.is_host():
		return
	var only = session.args.get("new-items", "") # testing: --blackout-new-items=gun_oil,bad_penny
	for spec in get_script().new_items():
		for r in gs.MAIN_item_resource_array:
			if r.id == int(spec.id):
				r.distribution_enabled = spec.key in keys and (not only is String or only == "" or spec.key in only.split(","))


## Host: does everyone get something from the briefcase before the next load?
func deals_now() -> bool:
	return true


## On every machine, for the user's instance.
func use_item(_interaction: Node, _id: int, _packet: Dictionary) -> void:
	pass


## Its own say in what this player can't use now (`invalid`: by item id). True if it changed anything.
func rule_out(_socket: int, _invalid: Array) -> bool:
	return false


## Host: has the briefcase run out of this one, for this round? See `supply` in gun_adapter.gd's needs().
func is_out_of(id: int) -> bool:
	if session.args.has("new-items"): # testing: lots of them
		return false
	return ([needs()] + playing().map(func(a): return a.needs())).any(
		func(n): return int(_handed.get(id, 0)) >= int(n.get("supply", {}).get(id, 1 << 30)))


## Host: someone took one.
func handed_out(id: int) -> void:
	_handed[id] = int(_handed.get(id, 0)) + 1


func discardable() -> Array:
	return playing().reduce(func(ids, a): return ids + a.discardable(), [])


## The game's item code goes first; true: this one's ours, and it's been done.
func play_item(interaction: Node, id: int, packet: Dictionary) -> bool:
	if id in own_items() and not Discard.is_discard(packet):
		use_item(interaction, id, packet)
		return true
	for a in playing():
		if Discard.is_discard(packet):
			if id in a.discardable():
				a.play_discard(interaction, id)
				return true
		elif id in a.own_items():
			a.play_item(interaction, id, packet)
			return true
	return false


## The game's list of what this player can't use now, with the mutations' say. `stealable`: gives the
## ids of the items in front of everyone else.
func restrict_items(props, invalid: Array, stealable: Callable) -> void:
	var changed := rule_out(int(props.socket_number), invalid)
	for a in playing():
		changed = a.restrict_items(int(props.socket_number), invalid) or changed
	# The game greys out adrenaline when there's nothing to steal, but it decided that before we
	# ruled anything out. Stealing can't be cancelled: with nothing clickable the turn would never end.
	if changed and not props.is_stealing_item and not GameItems.can_steal(stealable.call(), invalid):
		invalid[GameItems.ADRENALINE] = true


# --- What happens at the table (on every machine, from the hooks) ---------------------------------------------

func load_started() -> void:
	session.dev.touch()
	var table = session.table
	if table.round_index() != _round:
		_round = table.round_index()
		pace = {"seconds": 0.0, "loads": 0, "shots": 0, "items": 0}
		for a in playing():
			a.on_new_round()
	pace.loads += 1
	loads += 1
	if loads == 1:
		session.begin()
	session.dev.load_snapshots(loads)
	var counts: Array[int] = table.visible_counts()
	var event := {
		"type": "load", "lives": counts[0], "blanks": counts[1],
		"round_index": _round, "final_round": table.is_final_round(),
	}
	for a in playing():
		a.on_load(event)


## The gun is about to go off. Returns the shot; the game should do shot.damage.
func shot_fired(shooter: int, target: int, shell: String, damage: int, packet: Dictionary) -> Dictionary:
	var shot := {"type": "shot", "shooter": shooter, "target": target, "shell": shell, "sawed": damage >= 2, "damage": damage}
	for a in playing():
		a.annotate(shot, packet)
	for a in playing():
		a.before_shot(shot)
	return shot


## A player's hands: "pick up", "shoot", "drop".
func gun_moved(_props, _what: String) -> void:
	pass


func shot_landed(shot: Dictionary) -> void:
	session.dev.touch()
	pace.shots += 1
	var hit = session.table.props(int(shot.target))
	shot["target_health_after"] = int(hit.health_current) if hit != null else 1
	for a in playing():
		a.on_shot(shot)


## Before the game applies it, so health and turn order are still what they were.
func item_used(props, packet: Dictionary) -> void:
	session.dev.touch()
	var user := int(packet.socket_number)
	var item := int(packet.item_id)
	if Discard.is_discard(packet):
		session.log_line("%s gets rid of item %d" % [session.table.name_of(user), item])
		for a in playing():
			a.on_discard({"type": "discard", "user": user, "item": item})
		return
	pace.items += 1
	var turning: bool = item == GameItems.REMOTE and session.is_host()
	var event := {
		"type": "item", "user": user, "item": item,
		"stolen_from": int(packet.item_socket_number) if packet.get("stealing_item", false) else -1,
		"chamber": String(packet.get("current_shell_in_chamber", "")),
		"health": int(props.health_current), "max_health": int(props.health_on_round_start),
		"phone_index": _to_int(packet.get("phone_verbal_index", -1)),
		"phone_shell": String(packet.get("phone_verbal_shell", "")),
		"next_socket": session.table.next_turn_socket(user) if turning else -1,
		"next_after": session.table.next_turn_socket(user, true) if turning else -1,
	}
	for a in playing():
		a.annotate(event, packet)
	for a in playing():
		a.on_item(event)


func player_jammed(user: int, target: int) -> void:
	session.dev.touch()
	for a in playing():
		a.on_jam({"type": "jam", "user": user, "target": target})


func shell_out(socket: int, cause: Dictionary) -> void:
	for a in playing():
		a.on_shell_out(socket, cause)


func round_won(winner: int) -> void:
	session.dev.touch()
	_handed = {} # the next round's items are dealt before its first load
	session.log_line("pace: the round took %d s, %d loads, %d shots, %d items" % [pace.seconds, pace.loads, pace.shots, pace.items])
	var p = session.table.props(winner)
	var event := {
		"type": "round_won", "winner": winner if p != null else -1,
		"health": int(p.health_current) if p != null else 0,
		"max_health": int(p.health_on_round_start) if p != null else 0,
	}
	for a in playing():
		a.on_round_won(event)


static func _to_int(v) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and v.is_valid_int():
		return v.to_int()
	return -1
