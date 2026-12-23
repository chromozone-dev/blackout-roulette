## Russian Roulette: a revolver with six chambers and one live round. On your turn you put it to your
## own head and pull. A click passes it on; a bang costs a charge, and it's loaded and spun again.
## Last one alive wins the round.
##
## It's the game's own table and turns: cylinder.gd is its list of shells, and this changes who gets
## shot, whose turn it is after, and when to load. sdk/gun/revolver/ is how it looks.
extends "../../sdk/gun/gun_mode.gd"

const Cylinder = preload("cylinder.gd")
const Looks = preload("../../sdk/gun/revolver/looks.gd")
const Odds = preload("odds.gd")
const Items = preload("items/catalog.gd")
const ActItem = preload("../../sdk/gun/items/act_item.gd")
const Stage = preload("../../sdk/gun/items/stage.gd")
const PickStage = preload("../../sdk/gun/items/pick_stage.gd")
const Roster = preload("../../sdk/roster.gd")
const ACTS := {
	"gun_oil": preload("items/gun_oil.gd"),
	"loose_round": preload("items/loose_round.gd"),
	"bad_penny": preload("items/bad_penny.gd"),
	"dentists_mirror": preload("items/dentists_mirror.gd"),
	"toe_tag": preload("items/toe_tag.gd"),
}
const TagOnTable = preload("items/tag_on_table.gd")

const INFO := {
	"id": "russian_roulette", "title": "RUSSIAN ROULETTE", "everyone": true,
	"about": "A revolver, six chambers, one live round. Pull the trigger on yourself, then pass it on. Everyone needs the mod.",
}
## The handsaw, magnifying glass and beer work a shotgun, and skipping someone's turn would be a favour.
## A load only ever costs one charge, so with a steady supply of ways to get one back a round wouldn't end.
const NEEDS := {
	"charges": 2, "items": [2, 1, 1, 1], "text": "2 charges and few items",
	"without": [GameItems.HANDSAW, GameItems.MAGNIFIER, GameItems.JAMMER, GameItems.BEER],
	"supply": {GameItems.CIGARETTES: 1},
}
## Seconds the round to load stays up: the revolver is loaded and spun meanwhile.
const SHELL_SHOW := 3.2
## The host's flip, on the game's own item packet, so every player sees the same one.
const PENNY_KEY := "blackout_penny"
## On an item packet that says nothing any more about what's in the chamber.
const HUSHED_KEY := "blackout_hushed"
const NOBODY := -1

var _looks: Looks
var _shell_show := -1.0   # the game's own
var _pulled := false      # host: whoever's turn it is has pulled the trigger
var _went_off := false    # host: and it went off
var _let_off := false     # host: heads, so it passes them by
var _owed := 0            # pulls they still have to do after the next one: tails
var _again := false       # they've just done one of those
var _left := Cylinder.CHAMBERS # chambers to come, as everyone can count
var _installed: Array = []     # keys of the new items this machine can show
var _seen := false             # what the mirror shows, if it's this machine's player who looks
var _picking := NOBODY         # who's holding a toe tag and has to say who it's for
var _tag := {}                 # the one that's out: {by, on}. `on` gets the gun when `by` is done with it.
var _tag_there: TagOnTable     # and how it lies there


static func new_items() -> Array:
	return Items.specs(ActItem, ACTS)


func needs() -> Dictionary:
	return NEEDS


func banner() -> Array:
	return ["ONE LIVE ROUND, SIX CHAMBERS", "PULL, THEN PASS IT ON"]


func enter() -> void:
	var gs = session.table.game_state()
	if gs != null: # every machine runs this timer
		_shell_show = gs.MAIN_sequence_visible_duration
		gs.MAIN_sequence_visible_duration = SHELL_SHOW
	_looks = Looks.new()
	_looks.session = session
	_looks.about = "PULL THE TRIGGER ON YOURSELF.\nIF IT CLICKS, PASS IT ON."
	session.add_child(_looks)


func leave() -> void:
	_deal([])
	var gs = session.table.game_state()
	if gs != null and _shell_show >= 0.0:
		gs.MAIN_sequence_visible_duration = _shell_show
	if is_instance_valid(_looks):
		_looks.remove()
	_looks = null
	_untag()


# --- Its own items ------------------------------------------------------------------------------------------

func prepare() -> void:
	_installed = await ItemInstaller.of(session).installed()


func report() -> Dictionary:
	return {"items": _installed}


## Host: they go in the briefcase once everyone's computer has them.
func on_roster() -> void:
	var theirs := {}
	var said: Dictionary = session.reports(session.GAMEMODE)
	for id in said:
		theirs[id] = said[id].get("items", []) if said[id].get("items", []) is Array else []
	var shared: Array = Roster.shared(_installed, theirs)
	_deal(Items.CATALOG.filter(func(item): return item.key in shared).map(func(item): return item.id))


func _deal(ids: Array) -> void:
	var gs = session.table.game_state()
	if gs == null or not session.is_host():
		return
	for r in gs.MAIN_item_resource_array:
		if r.id in own_items():
			r.distribution_enabled = r.id in ids and _wanted(r.id)


## Testing: --blackout-new-items=gun_oil,bad_penny
func _wanted(id: int) -> bool:
	var only = session.args.get("new-items", "")
	return not only is String or only == "" or Items.CATALOG.any(func(item): return item.id == id and item.key in only.split(","))


func own_items() -> Array:
	return Items.ids()


## With one chamber left there's nowhere to put another round, and with one other player there's nobody to pick.
func rule_out(socket: int, invalid: Array) -> bool:
	var out := []
	if _left <= 1:
		out.append(Items.LOOSE_ROUND)
	if _others(socket).size() < 2:
		out.append(Items.TOE_TAG)
	out = out.filter(func(id): return id < invalid.size() and not invalid[id])
	for id in out:
		invalid[id] = true
	return not out.is_empty()


## Host: no more toe tags once there's nobody to pick from.
func is_out_of(id: int) -> bool:
	return super(id) or (id == Items.TOE_TAG and not session.args.has("new-items") and _others(NOBODY).size() < 3)


## Everyone still in it but this one.
func _others(socket: int) -> Array:
	return session.table.all_props().filter(func(p): return int(p.health_current) > 0 and int(p.socket_number) != socket).map(
		func(p): return int(p.socket_number))


## The host's own packet says nothing about the chamber either: fill it in for whoever judges it there.
func item_used(props, packet: Dictionary) -> void:
	if session.is_host() and packet.get(HUSHED_KEY, false) and not shell_queue().is_empty():
		packet = packet.duplicate()
		packet.current_shell_in_chamber = shell_queue()[0]
	super(props, packet)


## Right away, not when the act shows it: the host has to know before the next pull.
func use_item(interaction: Node, id: int, packet: Dictionary) -> void:
	var user := int(packet.socket_number)
	var result: Dictionary = packet.get(PENNY_KEY, {}) if packet.get(PENNY_KEY, {}) is Dictionary else {}
	var chambers := shell_queue()
	match id:
		Items.GUN_OIL:
			_left = Cylinder.CHAMBERS
			if session.is_host():
				chambers.assign(Cylinder.spun_again(chambers, session.rng))
		Items.LOOSE_ROUND:
			if session.is_host() and not Cylinder.slip_in(chambers, session.rng):
				session.log_line("no empty chamber to slip a round into")
		Items.BAD_PENNY:
			_let_off = bool(result.get("heads", false))
			_owed = 0 if _let_off else _owed + 1
		Items.DENTISTS_MIRROR:
			if user == session.table.local_socket(): # nobody else's machine knows
				result = {"live": _seen}
		Items.TOE_TAG:
			_picking = user
	for item in ItemInstaller.of(session).items:
		if item.id == id and id == Items.TOE_TAG:
			PickStage.play_for(session, interaction, item, packet, _tag_goes.bind(user), _tag_place, _tag_lands)
		elif item.id == id:
			Stage.play(session, interaction, item, result, _looks.lend)


# --- Who gets the gun next ----------------------------------------------------------------------------------

func picking() -> int:
	return _picking


## Who the tag they're holding is for. Anyone still in it but themselves; anything else, and the host waits for
## a better answer.
func pick(socket: int, who: int) -> void:
	if session.is_host() and socket == _picking and who in _others(socket):
		session.log_line("%s tags %s" % [session.table.name_of(socket), session.table.name_of(who)])
		session.tell("tag", {"by": socket, "on": who})


func receive(about: String, payload: Dictionary) -> void:
	match about:
		"mirror":
			_seen = bool(payload.get("live", false))
		"tag": # it takes the place of one that was out already
			_untag()
			_tag = {"by": int(payload.by), "on": int(payload.on)}
			_picking = NOBODY


## For the act: who `user` picked, once that's known. NOBODY: not yet.
func _tag_goes(user: int) -> int:
	return int(_tag.on) if int(_tag.get("by", NOBODY)) == user and _picking == NOBODY else NOBODY


func _tag_place(on: int) -> Transform3D:
	return TagOnTable.place(session.table.props(on))


func _tag_lands(on: int) -> void:
	if int(_tag.get("on", NOBODY)) == on and not is_instance_valid(_tag_there):
		_tag_there = TagOnTable.leave(session, ItemInstaller.of(session).items.filter(func(i): return i.id == Items.TOE_TAG)[0], session.table.props(on))


## Whoever's tagged, for that one turn, whichever way it goes round. If they're out of it by then: the usual one.
func next_up(from: int, usual: int) -> int:
	return int(_tag.on) if int(_tag.get("by", NOBODY)) == from and int(_tag.on) in _others(from) else usual


## Somebody else has the gun now, tagged or not: the tag has done its work.
func turn_started(socket: int) -> void:
	_picking = NOBODY
	if not _tag.is_empty() and socket != int(_tag.by):
		_untag()


func _untag() -> void:
	_tag = {}
	if is_instance_valid(_tag_there):
		_tag_there.go()
	_tag_there = null


func tick(delta: float) -> void:
	if not _tag.is_empty() and not int(_tag.on) in _others(NOBODY): # they left
		_untag()
	super(delta)


# --- Rules ------------------------------------------------------------------------------------------------

func shape_load(game_state) -> void:
	if session.is_host():
		var lives := Cylinder.lives_for(session.table.vars().active_match_customization_dictionary,
			session.table.round_index(), int(game_state.MAIN_active_sequence_index_to_pull))
		if session.args.has("live"): # testing: a live's nearly always next
			lives = Cylinder.CHAMBERS - 1
		for d in [game_state.MAIN_active_sequence_dict, game_state.MAIN_active_sequence_dict_send]:
			d.sequence = Cylinder.shown(lives)
			d.sequence_visible = Cylinder.shown(lives)
		game_state.MAIN_active_sequence_dict.sequence_in_shotgun = Cylinder.spun(lives, session.rng)
	super(game_state)


## You can only shoot yourself.
func targets(shooter: int, _alive: Array) -> Array:
	return [shooter]


func begin_request(packet: Dictionary) -> bool:
	if session.is_host() and packet.get("packet alias", "") == "shoot user request":
		packet.socket_to_shoot = packet.sent_from_socket
	return super(packet)


func stamp(packet: Dictionary) -> void:
	if session.is_host():
		if packet.get("packet alias", "") == "shoot user" and Cylinder.over_after_next(shell_queue()):
			packet.shooter_sequence_length_after_eject = 0 # the game revives faster before a load
		elif packet.get("packet alias", "") == "interact with item" and not packet.has(HUSHED_KEY): # it comes past more than once
			_stamp_item(packet)
	super(packet)


## The game tells every machine what's in the chamber with each item, whoever it's for. Here that's the one thing
## nobody may know: only whoever looks in the mirror hears it, just before they use it.
func _stamp_item(packet: Dictionary) -> void:
	packet[HUSHED_KEY] = true
	packet.current_shell_in_chamber = ""
	match int(packet.item_id):
		Items.BAD_PENNY:
			packet[PENNY_KEY] = {"heads": session.rng.randf() < 0.5}
			if packet[PENNY_KEY].heads:
				packet.ending_turn_after_item_use = true
		Items.DENTISTS_MIRROR:
			session.tell("mirror", {"live": not shell_queue().is_empty() and shell_queue()[0] == Cylinder.LIVE}, int(packet.socket_number))


## The next player is up once you've pulled the trigger as often as you have to, and not before.
func turn_over(_from: int, _passing: bool, _empty: bool) -> Dictionary:
	var empty := _went_off or Cylinder.is_spent(shell_queue())
	var out := {"passing": _let_off or (_pulled and (empty or not _again)), "empty": empty}
	_pulled = false
	_went_off = false
	_let_off = false
	return out


func make_tracker():
	return Odds.new()


# --- On every machine ---------------------------------------------------------------------------------------

func load_started() -> void:
	super()
	_left = Cylinder.CHAMBERS
	_owed = 0
	_again = false
	_looks.load_up(session.table.visible_counts()[0])
	session.dev.gun_snapshots("loading", [1.0, 1.8, 2.3, 2.6, 3.2, 3.8, 4.4, 5.0, 5.2, 5.4, 5.6])


func shot_fired(shooter: int, target: int, shell: String, damage: int, packet: Dictionary) -> Dictionary:
	_pulled = true
	_went_off = shell == Cylinder.LIVE
	_left -= 1
	_again = _owed > 0 and not _went_off
	_owed = maxi(_owed - 1, 0)
	if _again and _left > 0 and shooter == session.table.local_socket():
		session.later(2.5, session.hud.show_note.bind("Tails: pull it again.", 4.0))
	_looks.pull(shooter, shell == Cylinder.LIVE)
	var p = session.table.props(shooter)
	if shell == Cylinder.LIVE and p != null:
		session.dev.gun_snapshots("live_%s" % ("fp" if p.is_active else "tp"), [0.0, 0.03, 0.06, 0.1, 0.15, 0.2, 0.3, 0.5, 0.9, 1.4])
	return super(shooter, target, shell, damage, packet)


func round_won(winner: int) -> void:
	_untag()
	super(winner)


func gun_moved(props, what: String) -> void:
	_looks.move(props, what)
	if what == "pick up":
		session.dev.gun_snapshots("pick_up_%s" % ("fp" if props.is_active else "tp"), [0.5, 0.9, 1.5, 2.5])
