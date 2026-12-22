## Double Barrel in Buckshot Roulette. barrels.gd has the rules and how the choice travels;
## barrel_hud.gd shows and picks it; ../gun is how the gun looks and sounds.
##
## Adds to events: barrel (which one it was about, or -1) and, on a shot, both and lives (how many of
## the shells it fired were live).
extends "../../../sdk/gun/gun_adapter.gd"

const GameItems = preload("../../../sdk/gun/game_items.gd")
const Barrels = preload("barrels.gd")
const BarrelTracker = preload("barrel_tracker.gd")
const BarrelHud = preload("barrel_hud.gd")
const Gun = preload("../gun/double_barrel_gun.gd")

const NEEDS := {
	"charges": 2, "items": [2, 0, 2, 0], "text": "2 charges and 2 items every other load",
	"without": [GameItems.PHONE], # it has nothing to say with two shells or fewer
}
## Always the same two shells, so no need to study them: seconds they stay up.
const SHELL_SHOW := 1.2

var barrels := Barrels.new()
var _hud: BarrelHud
var _gun: Gun
var _shell_show := -1.0 # the game's own


func needs() -> Dictionary:
	return NEEDS


func enter() -> void:
	var gs = session.table.game_state()
	if gs != null: # every machine runs this timer
		_shell_show = gs.MAIN_sequence_visible_duration
		gs.MAIN_sequence_visible_duration = minf(SHELL_SHOW, _shell_show)
	_hud = BarrelHud.new()
	_hud.session = session
	_hud.barrels = barrels
	session.add_child(_hud)
	_gun = Gun.new()
	_gun.session = session
	_gun.table = session.table
	_gun.barrels = barrels
	session.add_child(_gun)


func leave() -> void:
	var gs = session.table.game_state()
	if gs != null and _shell_show >= 0.0:
		gs.MAIN_sequence_visible_duration = _shell_show
	_hud.queue_free()
	_gun.remove()


func make_tracker() -> BarrelTracker:
	return BarrelTracker.new()


# --- The choice, and what it does ------------------------------------------------------------------------

func shape_load(full: Dictionary, sent: Dictionary) -> void:
	for d in [full, sent]:
		d.sequence = ["live", "blank"]
		d.sequence_visible = ["live", "blank"]
	full.sequence_in_shotgun = ["live", "blank"] if session.rng.randf() < 0.5 else ["blank", "live"]


func mark_request(packet: Dictionary) -> void:
	barrels.mark_request(packet)


func begin_request(packet: Dictionary) -> void:
	if not session.is_host():
		return
	var p = session.table.props(int(packet.get("sent_from_socket", -1)))
	if p != null and p.has_turn and session.table.current_turn_socket() == int(p.socket_number):
		barrels.begin(packet, mode.shell_queue())


func end_request(_packet: Dictionary) -> void:
	barrels.end()


func stamp(packet: Dictionary) -> void:
	if barrels.stamp(packet, mode.shell_queue()):
		session.log_line("%s: %s barrel" % [packet["packet alias"], Barrels.NAMES[Barrels.of(packet)].to_lower()])


func annotate(event: Dictionary, packet: Dictionary) -> void:
	event["barrel"] = Barrels.of(packet)
	if event.type == "shot":
		event["both"] = event.barrel == Barrels.BOTH
		event["lives"] = Barrels.lives_of(packet)


func before_shot(shot: Dictionary) -> void:
	if shot.both and shot.lives >= 2:
		shot.damage *= 2 # someone inverted the blank: both hit
	if shot.barrel >= 0:
		_gun.fired(shot.shooter, shot.barrel, shot.lives)


# --- What happens at the table -----------------------------------------------------------------------------

func on_new_round() -> void:
	barrels.new_round()


func on_load(_event: Dictionary) -> void:
	_gun.reload(barrels.loaded.duplicate())
	barrels.load_shells()
	_hud.on_load()


func on_shot(event: Dictionary) -> void:
	if event.barrel >= 0:
		_hud.on_shot(event.shooter, event.barrel)


func on_item(event: Dictionary) -> void:
	if event.barrel < 0:
		return
	_hud.on_item(event.user, event.item, event.barrel)
	if event.item == GameItems.MAGNIFIER:
		_gun.aim(event.user, event.barrel)


func on_shell_out(socket: int, cause: Dictionary) -> void:
	var barrel := Barrels.of(cause)
	if barrel < 0:
		return
	barrels.spend(barrel, socket)
	if session.is_host():
		barrels.removed(barrel, mode.shell_queue())


func on_round_won(_event: Dictionary) -> void:
	_hud.on_round_over()
