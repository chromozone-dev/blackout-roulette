## Last Call in Buckshot Roulette: the bar's drinks, and a referee who follows the shells.
extends "../bar/bar_adapter.gd"

const Referee = preload("referee.gd")


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials, mode.make_tracker())
