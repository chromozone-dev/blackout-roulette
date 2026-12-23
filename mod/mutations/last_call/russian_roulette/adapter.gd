## Last Call in Russian Roulette: the bar's drinks, a referee who follows the cylinder, and the pot on
## everyone's screen.
extends "../bar/bar_adapter.gd"

const GameItems = preload("../../../sdk/gun/game_items.gd")
const Referee = preload("referee.gd")
const Pot = preload("pot.gd")
const PotView = preload("pot_view.gd")

## Each of these saves a charge, and a load only ever costs one: with more of them a round wouldn't end.
## The drinks take the cigarettes' place.
const NEEDS := {
	"without": [GameItems.CIGARETTES],
	"supply": {Items.MOONSHINE: 1, Items.LIQUID_COURAGE: 1, Items.ROUND_ON_THE_HOUSE: 1},
}

var _pot := Pot.new() # what this screen shows; the referee has its own
var _view: PotView


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials, mode.make_tracker())


func needs() -> Dictionary:
	return NEEDS


func banner() -> Array:
	return ["EVERY CLICK FILLS THE POT, THE BANG DRINKS IT"] if mutation.rules().get(Pot.RULE, {}).get("enabled", false) else []


func enter() -> void:
	super()
	_view = PotView.new()
	session.add_child(_view)


func leave() -> void:
	super()
	if is_instance_valid(_view):
		_view.queue_free()


func on_load(event: Dictionary) -> void:
	super(event)
	_show(event)


func on_shot(event: Dictionary) -> void:
	super(event)
	_show(event)


func on_round_won(event: Dictionary) -> void:
	super(event)
	_view.show_pot("", -1)


func _show(event: Dictionary) -> void:
	var rules: Dictionary = mutation.rules()
	_pot.hear(event, rules)
	var rule: Dictionary = rules.get(Pot.RULE, {})
	_view.show_pot(rule.get("kind", ""), _pot.count(rule) if rule.get("enabled", false) else -1)
