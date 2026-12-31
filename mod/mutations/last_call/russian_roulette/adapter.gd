## Last Call in Russian Roulette: the bar's drinks, a referee who follows the cylinder, and the pot on
## everyone's screen.
extends "../bar/bar_adapter.gd"

const Referee = preload("referee.gd")
const Pot = preload("pot.gd")
const PotGlass = preload("../pot_glass.gd")

## Each of these saves a charge, and a load only ever costs one: with more of them a round wouldn't end.
## The drinks take the cigarettes' place.
const NEEDS := {
	"without": [GameItems.CIGARETTES],
	"supply": {Items.MOONSHINE: 1, Items.LIQUID_COURAGE: 1, Items.ROUND_ON_THE_HOUSE: 1},
}

var _view: PotGlass


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials, mode.make_tracker())


func needs(_players := 4) -> Dictionary:
	return NEEDS


func banner() -> Array:
	return ["EVERY CLICK FILLS THE POT, THE BANG DRINKS IT"] if mutation.rules().get(Pot.RULE, {}).get("enabled", false) else []


func enter() -> void:
	super()
	_view = PotGlass.new(session, Pot.new())
	session.add_child(_view)


func leave() -> void:
	super()
	if is_instance_valid(_view):
		_view.queue_free()


func on_load(event: Dictionary) -> void:
	super(event)
	_view.hear(event, mutation.rules())


func on_shot(event: Dictionary) -> void:
	super(event)
	_view.hear(event, mutation.rules())


func on_round_won(event: Dictionary) -> void:
	super(event)
	_view.hear(event, mutation.rules())
