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
const Roster = preload("../../sdk/roster.gd")
const ACTS := {
	"gun_oil": preload("items/gun_oil.gd"),
	"loose_round": preload("items/loose_round.gd"),
	"bad_penny": preload("items/bad_penny.gd"),
}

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

var _looks: Looks
var _shell_show := -1.0   # the game's own
var _pulled := false      # host: whoever's turn it is has pulled the trigger
var _went_off := false    # host: and it went off
var _let_off := false     # host: heads, so it passes them by
var _owed := 0            # pulls they still have to do after the next one: tails
var _again := false       # they've just done one of those
var _left := Cylinder.CHAMBERS # chambers to come, as everyone can count
var _installed: Array = []     # keys of the new items this machine can show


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


## With one chamber left there's nowhere to put it.
func rule_out(_socket: int, invalid: Array) -> bool:
	if _left > 1 or invalid.size() <= Items.LOOSE_ROUND:
		return false
	invalid[Items.LOOSE_ROUND] = true
	return true


## Right away, not when the act shows it: the host has to know before the next pull.
func use_item(interaction: Node, id: int, packet: Dictionary) -> void:
	var flip: Dictionary = packet.get(PENNY_KEY, {}) if packet.get(PENNY_KEY, {}) is Dictionary else {}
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
			_let_off = bool(flip.get("heads", false))
			_owed = 0 if _let_off else _owed + 1
	for item in ItemInstaller.of(session).items:
		if item.id == id:
			Stage.play(session, interaction, item, flip, _looks.lend)


# --- Rules ------------------------------------------------------------------------------------------------

func shape_load(game_state) -> void:
	if session.is_host():
		var lives := Cylinder.lives_for(session.table.vars().active_match_customization_dictionary,
			session.table.round_index(), int(game_state.MAIN_active_sequence_index_to_pull))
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
		elif packet.get("packet alias", "") == "interact with item" and int(packet.item_id) == Items.BAD_PENNY and not packet.has(PENNY_KEY):
			packet[PENNY_KEY] = {"heads": session.rng.randf() < 0.5}
			if packet[PENNY_KEY].heads:
				packet.ending_turn_after_item_use = true
	super(packet)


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


func gun_moved(props, what: String) -> void:
	_looks.move(props, what)
	if what == "pick up":
		session.dev.gun_snapshots("pick_up_%s" % ("fp" if props.is_active else "tp"), [0.5, 0.9, 1.5, 2.5])
