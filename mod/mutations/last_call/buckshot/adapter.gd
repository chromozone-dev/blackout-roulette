## Last Call in Buckshot Roulette: the bar's drinks, and a referee who follows the shells.
extends "../bar/bar_adapter.gd"

const Referee = preload("referee.gd")

## Seconds from an event to its cards, so they land with the animation.
const DELAY := {"load": 1.0, "shot": 0.5, "item": 2.4, "discard": 1.6, "jam": 1.2, "round_won": 2.0}


func make_referee(rules: Dictionary, dials: Dictionary) -> Referee:
	return Referee.new(rules, dials, mode.make_tracker())


func _judge(event: Dictionary) -> void:
	mutation.judge(event, DELAY[event.type])


func on_load(event: Dictionary) -> void:
	_judge(event)


func on_shot(event: Dictionary) -> void:
	_judge(event)


func on_item(event: Dictionary) -> void:
	_judge(event)


func on_discard(event: Dictionary) -> void:
	_judge(event)


func on_jam(event: Dictionary) -> void:
	_judge(event)


func on_round_won(event: Dictionary) -> void:
	_judge(event)
