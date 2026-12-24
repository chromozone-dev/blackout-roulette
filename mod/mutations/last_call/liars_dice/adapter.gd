## Last Call in Liar's Dice: a referee who hears every bid and waits for the dice, and the pot on everyone's
## screen. Nobody has a briefcase here, so there's nothing of ours in it.
extends "../../../modes/liars_dice/adapter.gd"

const Referee = preload("referee.gd")
const Pot = preload("pot.gd")
const PotGlass = preload("../pot_glass.gd")

## Seconds from an event to its cards.
const DELAY := {"load": 1.0, "call": 0.5, "shot": 0.5, "round_won": 2.0}

var _view: PotGlass


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials)


func banner() -> Array:
	return ["EVERY RAISE FILLS THE POT, THE LOSER DRINKS IT"] if mutation.rules().get(Pot.RULE, {}).get("enabled", false) else []


func enter() -> void:
	_view = PotGlass.new(session, Pot.new())
	session.add_child(_view)


func leave() -> void:
	if is_instance_valid(_view):
		_view.queue_free()


# --- What the referee hears ----------------------------------------------------------------------------------

func _hear(event: Dictionary) -> void:
	mutation.judge(event, DELAY.get(event.type, 0.0))
	_view.hear(event, mutation.rules())


## Only for which round it is.
func on_load(event: Dictionary) -> void:
	_hear(event)


func on_hand(event: Dictionary) -> void:
	_hear(event)


func on_bid(event: Dictionary) -> void:
	_hear(event)


func on_dice_item(event: Dictionary) -> void:
	_hear(event)


func on_call(event: Dictionary) -> void:
	_hear(event)


func on_left(event: Dictionary) -> void:
	_hear(event)


func on_shot(event: Dictionary) -> void:
	_hear(event)


func on_round_won(event: Dictionary) -> void:
	_hear(event)


# --- The briefcase (last_call.gd asks): there isn't one ----------------------------------------------------------

func prepare() -> void:
	pass


func report() -> Dictionary:
	return {}


func on_roster() -> void:
	pass


func share_items() -> Dictionary:
	return {}


func take_items(_shared: Dictionary) -> void:
	pass


## Nothing's missing.
func note() -> String:
	return ""
