## Last Call at any table with the gun: our drinks in the briefcase (items.gd), what they do, pouring
## them out, and telling the referee what happens. A gamemode's adapter extends this and brings the referee.
##
## Everyone needs the mod to see and play the drinks, so the host only deals them when everyone has
## the same build (sdk/roster.gd) and they installed on every machine. It decides what's hidden or
## random and stamps it on the game's own packets, so every player applies the same result: the
## Moonshine roll on the item, a Liquid Courage save on the shot.
extends "../../../sdk/gun/gun_adapter.gd"

const Roster = preload("../../../sdk/roster.gd")
const Items = preload("items.gd")
const Moonshine = preload("moonshine.gd")
const Courage = preload("courage.gd")
const ItemInstaller = preload("../../../sdk/gun/items/installer.gd")
const DrinkItem = preload("drink_item.gd")
const GameItems = preload("../../../sdk/gun/game_items.gd")
const Wav = preload("../../../sdk/fx/wav.gd")
const Drinking = preload("drinking.gd")

const POUR_HINT := "\nX: POUR IT OUT"
## Seconds from an event to its cards, so they land with the animation.
const DELAY := {"load": 1.0, "shot": 0.5, "item": 2.4, "discard": 1.6, "jam": 1.2, "round_won": 2.0}

var installed: Array = [] # keys of the drinks this machine can show and play
var items_on := false     # the host's word
var items_reason := ""
var items_dealt: Array = [] # keys in the briefcase this match
var courage := Courage.new()
var pour_sounds := {}     # item id -> AudioStreamWAV (null: silent)


## The one who calls the drinks (bar_referee.gd), with the host's rules.
func make_referee(_rules: Dictionary, _dials: Dictionary):
	return null


## What else to say when the match starts.
func banner() -> Array:
	return []


# --- What goes in the briefcase ------------------------------------------------------------------------

## Always, whatever ends up in play: the game needs to have them before anyone knows.
func prepare() -> void:
	var there: Array = await ItemInstaller.of(session).installed()
	installed = Items.ORDER.filter(func(k): return k in there)
	for p in session.table.all_props(): # the game's own beer can be poured out too
		var wrong := DrinkItem.install_beer_pour(p)
		if wrong != "":
			session.log_line("beer pouring FAILED: %s. No new items this match." % wrong)
			installed = []
			break
	_load_pour_sounds()


func _load_pour_sounds() -> void:
	for id in Items.POURABLE:
		var name := "beer"
		if id != GameItems.BEER:
			name = String(DrinkItem.SPECS[Items.key_of(id)].model).get_basename()
		var stream := Wav.load_file(session.path("assets").path_join(name + "_pour.wav"))
		if stream == null:
			session.log_line("couldn't load %s_pour.wav: pouring it is silent" % name)
		pour_sounds[id] = stream


func report() -> Dictionary:
	return {"items": installed}


## Host: decide, and put them in the game's item pool.
func on_roster() -> void:
	var d: Dictionary = session.decide(session.settings.items)
	var theirs := {}
	var said: Dictionary = session.reports(mutation.id)
	for id in said:
		theirs[id] = said[id].get("items", []) if said[id].get("items", []) is Array else []
	var shared: Array = Roster.shared(installed, theirs)
	var options = session.settings.options.last_call
	var keys: Array = shared.filter(func(k): return options.item_enabled(k))
	if session.args.get("new-items") is String: # testing: --blackout-new-items=round_on_the_house,moonshine
		keys = keys.filter(func(k): return k in String(session.args["new-items"]).split(","))
	var reason: String = d.reason
	if not mutation.on:
		reason = "they belong to Last Call, which is off"
	elif installed.is_empty():
		reason = "the new items didn't install on the host"
	elif shared.is_empty():
		reason = "the new items didn't install for someone"
	elif keys.is_empty():
		reason = "every new item is switched off in settings"
	var on: bool = mutation.on and d.everyone and not keys.is_empty()
	_set_items(on, keys if on else [], reason)
	for r in session.table.game_state().MAIN_item_resource_array:
		var key := Items.key_of(int(r.id))
		if key != "":
			r.distribution_enabled = key in items_dealt
			if session.args.has("new-items"): # testing: lots of them
				r.max_amount_on_table = 2


func share_items() -> Dictionary:
	return {"on": items_on, "keys": items_dealt, "reason": items_reason}


func take_items(shared: Dictionary) -> void:
	var before := items_dealt
	var keys: Array = shared.get("keys", []) if shared.get("keys", []) is Array else []
	_set_items(bool(shared.get("on", false)), keys, String(shared.get("reason", "")))
	if items_on and items_dealt != before:
		session.hud.show_note(_in_the_briefcase(), 6.0)


func _set_items(on: bool, keys: Array, reason: String) -> void:
	if on != items_on or keys != items_dealt or reason != items_reason:
		session.log_line("items %s: %s %s" % ["on" if on else "off", reason, keys])
	items_on = on
	items_dealt = keys
	items_reason = reason


## Host: which new items are in, or why there aren't any.
func note() -> String:
	if items_on:
		return _in_the_briefcase()
	if session.settings.items == Roster.OFF:
		return ""
	var who: String = session.missing_names()
	return "No new items this match: %s%s." % [items_reason, " (%s)" % who if who != "" else ""]


func _in_the_briefcase() -> String:
	return "New in the briefcase this match: %s." % ", ".join(items_dealt.map(func(k): return Items.label_of(k)))


# --- Drinking them ------------------------------------------------------------------------------------------

func on_new_round() -> void:
	courage.clear()


func own_items() -> Array:
	return Items.ORDER.map(func(k): return int(Items.CATALOG[k].id))


## Host: rolls the Moonshine, and says whether Liquid Courage saves a shot.
func stamp(packet: Dictionary) -> void:
	var table = session.table
	if Courage.is_shoot_packet(packet):
		if courage.stamp(packet):
			session.log_line("liquid courage saves %s" % table.name_of(int(packet.shooter_socket_self)))
	elif Moonshine.is_use_packet(packet) and not packet.has(Moonshine.PACKET_KEY):
		var p = table.props(int(packet.get("socket_number", -1)))
		if p != null:
			Moonshine.stamp(packet, int(p.health_current), int(p.health_on_round_start), session.rng.randf())
			session.log_line("moonshine for %s: %+d" % [table.name_of(int(packet.socket_number)), Moonshine.delta_of(packet)])


func annotate(event: Dictionary, packet: Dictionary) -> void:
	if event.type == "shot":
		event["saved"] = Courage.saved(packet) and event.shell == "live" and event.shooter == event.target
	elif event.type == "item" and event.item == Items.MOONSHINE:
		event["moonshine_delta"] = Moonshine.delta_of(packet)
		event["moonshine_good"] = Moonshine.good_of(packet)


## A saved live still goes off and they still black out; it just costs no charge.
func before_shot(shot: Dictionary) -> void:
	if shot.saved:
		shot.damage = 0
		courage.spend(shot.shooter)


func restrict_items(socket: int, invalid: Array) -> bool:
	if not courage.has(socket) or invalid.size() <= Items.LIQUID_COURAGE:
		return false
	invalid[Items.LIQUID_COURAGE] = true # one at a time
	return true


## Runs on every machine for the drinker's instance, so every player ends up in the same state.
func play_item(interaction: Node, id: int, packet: Dictionary) -> void:
	var p = interaction.properties
	var delta := 0
	match id:
		Items.MOONSHINE:
			delta = Moonshine.delta_of(packet)
		Items.ROUND_ON_THE_HOUSE:
			delta = Items.house_heal(int(p.health_current), int(p.health_on_round_start))
		Items.LIQUID_COURAGE:
			# Right away, not when the drink lands: the host must know before the next shot.
			courage.drink(int(p.socket_number))
	# The charges change now and show when the drink lands, like the game's cigarettes: two items
	# arriving together after a network hiccup must still add up the same on every machine.
	if delta != 0:
		p.health_current = maxi(int(p.health_current) + delta, 1)
	Drinking.on(interaction, session.dev).drink(id, delta)


# --- Pouring them out (X) --------------------------------------------------------------------------------------

func discardable() -> Array:
	return Items.POURABLE if items_on else []


func play_discard(interaction: Node, id: int) -> void:
	Drinking.on(interaction, session.dev).pour_out(id, pour_sounds.get(id))


## Your own drinks say so in their tooltip.
func tick(_delta: float) -> void:
	var p = session.table.props(session.table.local_socket()) if items_on else null
	if p == null:
		return
	for item in p.user_inventory_instance_array:
		if item == null or not is_instance_valid(item) or not int(item.get_child(1).item_id) in Items.POURABLE:
			continue
		var indicator = item.get_child(0)
		if not String(indicator.itemDescription).ends_with(POUR_HINT):
			indicator.itemDescription += POUR_HINT


## X over one of your drinks on your turn. Works on a greyed-out one too (a second Liquid Courage).
func input(event: InputEvent) -> bool:
	if not ((event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_X)
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X)):
		return false
	var p = session.table.props(session.table.local_socket())
	var item := pourable_under_pointer(p)
	if item == null:
		return false
	p.description.EndLerp()
	p.item_interaction.DiscardRequest(item)
	# If the host refuses (or it gets lost), don't leave the player unable to click anything.
	session.later(3.0, func():
		if is_instance_valid(p) and p.is_active and p.has_turn and not p.is_interacting_with_item and not p.is_holding_shotgun \
				and is_instance_valid(item) and session.table.current_turn_socket() == int(p.socket_number):
			p.permissions.SetMainPermission(true))
	return true


## The drink under the pointer, if it's yours to pour out right now, else null.
func pourable_under_pointer(p) -> Node3D:
	if p == null or not items_on or session.menu_open():
		return null
	if not p.has_turn or not p.major_permission_enabled or p.is_stealing_item or p.is_interacting_with_item or p.is_holding_shotgun:
		return null
	if p.camera_look.looking_active or not p.mouse_raycast.getting_selection:
		return null
	var branch = p.interaction.activeInteractionBranch
	if branch == null or not is_instance_valid(branch) or branch.interactionAlias != "item" or not branch.interactionAllowed:
		return null
	if int(branch.socket_number) != int(p.socket_number) or not int(branch.item_id) in Items.POURABLE:
		return null
	return branch.get_parent()


# --- What the referee hears ----------------------------------------------------------------------------------------

func _judge(event: Dictionary) -> void:
	mutation.judge(event, DELAY[event.type])


func on_load(event: Dictionary) -> void:
	_judge(event)


func on_shot(event: Dictionary) -> void:
	_judge(event)


func on_item(event: Dictionary) -> void:
	_judge(event)


func on_discard(event: Dictionary) -> void:
	_judge(event)


func on_jam(event: Dictionary) -> void:
	_judge(event)


func on_round_won(event: Dictionary) -> void:
	_judge(event)
