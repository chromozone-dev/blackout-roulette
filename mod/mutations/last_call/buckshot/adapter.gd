## Last Call in Buckshot Roulette: the bar's drinks, and a referee who follows the shells.
extends "../bar/bar_adapter.gd"

const Referee = preload("referee.gd")

## How many of our drinks the briefcase has each round: everyone's a drink for somebody.
const NEEDS := {"supply": {Items.MOONSHINE: 1, Items.LIQUID_COURAGE: 1, Items.ROUND_ON_THE_HOUSE: 1}}


func needs(_players := 4) -> Dictionary:
	return NEEDS


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials, mode.make_tracker())
