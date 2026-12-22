## Russian Roulette: a revolver with six chambers and one live round. On your turn you put it to your
## own head and pull. A click passes it on; a bang costs a charge, and it's loaded and spun again.
## Last one alive wins the round.
##
## It's the game's own table and turns: cylinder.gd is its list of shells, and this changes who gets
## shot, whose turn it is after, and when to load. gun/ is how it looks.
extends "../../sdk/gun/gun_mode.gd"

const Cylinder = preload("cylinder.gd")
const Looks = preload("gun/looks.gd")

const INFO := {
	"id": "russian_roulette", "title": "RUSSIAN ROULETTE", "everyone": true,
	"about": "A revolver, six chambers, one live round. Pull the trigger on yourself, then pass it on. Everyone needs the mod.",
}
## The handsaw, magnifying glass and beer work a shotgun, and skipping someone's turn would be a favour.
const NEEDS := {
	"charges": 2, "items": [2, 1, 1, 1], "text": "2 charges and few items",
	"without": [GameItems.HANDSAW, GameItems.MAGNIFIER, GameItems.JAMMER, GameItems.BEER],
}
## Seconds the round to load stays up: the revolver is loaded and spun meanwhile.
const SHELL_SHOW := 3.2

var _looks: Looks
var _shell_show := -1.0   # the game's own
var _pulled := false      # host: whoever's turn it is has pulled the trigger
var _went_off := false    # host: and it went off
var _out_of_time := -1    # who last let the clock run out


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
	session.add_child(_looks)


func leave() -> void:
	var gs = session.table.game_state()
	if gs != null and _shell_show >= 0.0:
		gs.MAIN_sequence_visible_duration = _shell_show
	if is_instance_valid(_looks):
		_looks.remove()
	_looks = null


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
		match packet.get("packet alias", ""):
			"shoot user":
				if Cylinder.over_after_next(shell_queue()): # the game revives faster before a load
					packet.shooter_sequence_length_after_eject = 0
			"timeout exceeded":
				_on_timeout(packet)
	super(packet)


## Letting the clock run out must not get you out of it: the turn comes straight back, once. Twice
## running, they've left the table.
func _on_timeout(packet: Dictionary) -> void:
	if not packet.timeout_type in ["turn", "shotgun target selection"] or packet.has("blackout_again"):
		return
	var again: bool = _out_of_time != int(packet.socket_number)
	_out_of_time = int(packet.socket_number) if again else -1
	packet["blackout_again"] = again
	if again:
		packet.next_turn_socket = packet.socket_number


## The next player is up once you've pulled the trigger, and not before (an item can end a turn that's
## nearly out of time).
func turn_over(_from: int, _passing: bool, _empty: bool) -> Dictionary:
	var out := {"passing": _pulled, "empty": _went_off or Cylinder.is_spent(shell_queue())}
	_pulled = false
	_went_off = false
	return out


# --- On every machine ---------------------------------------------------------------------------------------

func load_started() -> void:
	super()
	_looks.load_up(session.table.visible_counts()[0])
	session.dev.gun_snapshots("loading", [1.0, 1.8, 2.3, 2.6, 3.2, 3.8, 4.4, 5.0, 5.2, 5.4, 5.6])


func shot_fired(shooter: int, target: int, shell: String, damage: int, packet: Dictionary) -> Dictionary:
	_pulled = true
	_went_off = shell == Cylinder.LIVE
	_out_of_time = -1
	_looks.pull(shooter, shell == Cylinder.LIVE)
	if shell == Cylinder.LIVE:
		var p = session.table.props(shooter)
		session.dev.gun_snapshots("live_%s" % ("fp" if p.is_active else "tp"), [0.0, 0.03, 0.06, 0.1, 0.15, 0.2, 0.3, 0.5, 0.9, 1.4])
	return super(shooter, target, shell, damage, packet)


func gun_moved(props, what: String) -> void:
	_looks.move(props, what)
	if what == "pick up":
		session.dev.gun_snapshots("pick_up_%s" % ("fp" if props.is_active else "tp"), [0.5, 0.9, 1.5, 2.5])
