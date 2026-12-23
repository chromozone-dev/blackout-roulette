## Liar's Deck for tools/balance_sim.gd: the gamemode's own rounds, played by its own bots. A "load" is a hand.
extends "table.gd"

const Bot = preload("res://mod/modes/liars_deck/rules/bot.gd")
const Round = preload("res://mod/modes/liars_deck/rules/round.gd")
const Referee = preload("res://mod/mutations/last_call/liars_deck/referee.gd")
const Rules = preload("res://mod/mutations/last_call/liars_deck/rulebook.gd")

var _round: Round
var _bots := []
var _style := ""
var _plays := 0
var _nobody := 0


func title() -> String:
	return "LIAR'S DECK"


func charges() -> int:
	return 1


func more_charges() -> int:
	return 2


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset))


func tempo(rounds: int) -> String:
	return "%.1f hands and %.1f plays a round, nobody left after %.1f%%" % [loads / float(rounds), _plays / float(rounds), 100.0 * _nobody / rounds]


func run(preset: String, players: int, with_charges: int, style_name: String, rounds: int, final: bool) -> Dictionary:
	_style = style_name
	return super(preset, players, with_charges, style_name, rounds, final)


func begin_run() -> void:
	_plays = 0
	_nobody = 0


func play_load(players: int, turn: int, final: bool) -> int:
	if round_load == 0:
		_round = Round.new(range(players), max_health, rng, turn)
		_bots = range(players).map(func(_s): return Bot.new(_style, rng))
	send({"type": "load", "lives": 1, "blanks": 0, "round_index": 0, "final_round": final})
	send(_round.deal().events[0])
	while _round.is_on():
		var s: int = _round.turn if _round.aiming.is_empty() else _round.aiming[0]
		_hear(_round.play(s, _bots[s].move(_round.told(s))).events)
	return turn


func _hear(events: Array) -> void:
	for e in events:
		match e.type:
			"play":
				_plays += 1
				send(e)
			"call":
				send(e)
				if not e.aiming:
					_hear(_round.pull(e.shooters[0]).events)
			"shots":
				send(e)
				for shot in e.shots:
					if shot.live:
						health[shot.target] = maxi(health[shot.target] - 1, 0)
					send({"type": "shot", "shooter": shot.shooter, "target": shot.target, "shell": "live" if shot.live else "blank",
						"sawed": false, "damage": 1, "target_health_after": health[shot.target]})
