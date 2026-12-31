## Last Call in Liar's Dice: the bar's drinks, a referee who hears every bid and waits for the dice, and the pot on everyone's
## screen.
extends "../bar/bar_adapter.gd"

const Referee = preload("referee.gd")
const Pot = preload("pot.gd")
const PotGlass = preload("../pot_glass.gd")

## Each of these saves a charge, and a hand only ever costs one: with more of them a round wouldn't end.
## The drinks take the cigarettes' place.
const NEEDS := {
	"without": [GameItems.CIGARETTES],
	"supply": {Items.MOONSHINE: 1, Items.LIQUID_COURAGE: 1, Items.ROUND_ON_THE_HOUSE: 1},
}
## Seconds from an event to its cards, for what only happens here.
const DICE_DELAY := {"call": 0.5}

var _view: PotGlass


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials)


func needs(_players := 4) -> Dictionary:
	return NEEDS


func banner() -> Array:
	return ["EVERY RAISE FILLS THE POT, THE LOSER DRINKS IT"] if mutation.rules().get(Pot.RULE, {}).get("enabled", false) else []


func enter() -> void:
	super()
	_view = PotGlass.new(session, Pot.new())
	session.add_child(_view)


func leave() -> void:
	super()
	if is_instance_valid(_view):
		_view.queue_free()


# --- What the referee hears: the bar's events, and this table's own (modes/liars_dice/adapter.gd) ---------------------------

func _judge(event: Dictionary) -> void:
	mutation.judge(event, DELAY.get(event.type, DICE_DELAY.get(event.type, 0.0)))
	_view.hear(event, mutation.rules())


func on_hand(event: Dictionary) -> void:
	_judge(event)


func on_bid(event: Dictionary) -> void:
	_judge(event)


func on_dice_item(event: Dictionary) -> void:
	_judge(event)


func on_call(event: Dictionary) -> void:
	_judge(event)


func on_left(event: Dictionary) -> void:
	_judge(event)
