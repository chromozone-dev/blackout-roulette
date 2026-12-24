## Liar's Dice for tools/balance_sim.gd: the gamemode's own rounds, played by its own bots. A "load" is a hand.
extends "table.gd"

const Mode = preload("res://mod/modes/liars_dice/mode.gd")
const Bot = preload("res://mod/modes/liars_dice/rules/item_bot.gd")
const Round = preload("res://mod/modes/liars_dice/rules/item_round.gd")
const Referee = preload("res://mod/mutations/last_call/liars_dice/referee.gd")
const Rules = preload("res://mod/mutations/last_call/liars_dice/rulebook.gd")

var _round: Round
var _bots := []
var _style := ""
var _bids := 0


func title() -> String:
	return "LIAR'S DICE"


func charges() -> int:
	return Mode.CHARGES[4]


func more_charges() -> int:
	return 3


func usual(players: int) -> int:
	return Mode.CHARGES[players]


func make_referee(preset: String):
	return Referee.new(Rules.new().preset(preset))


func tempo(rounds: int) -> String:
	return "%.1f hands, %.1f bids and %.1f items used a round" % [loads / float(rounds), _bids / float(rounds), item_uses / float(rounds)]


func run(preset: String, players: int, with_charges: int, style_name: String, rounds: int, final: bool) -> Dictionary:
	_style = style_name
	return super(preset, players, with_charges, style_name, rounds, final)


func begin_run() -> void:
	_bids = 0


func play_load(players: int, turn: int, final: bool) -> int:
	if round_load == 0:
		_round = Round.new(range(players), max_health, {}, rng, turn)
		_bots = range(players).map(func(_s): return Bot.new(_style, rng))
	send({"type": "load", "lives": 1, "blanks": 0, "round_index": 0, "final_round": final})
	_round.hand_out()
	send(_round.shake().events[0])
	while _round.is_on():
		var bot = _bots[_round.turn]
		var item: Dictionary = bot.item(_round.told(_round.turn))
		if not item.is_empty():
			item_uses += 1
			send(_round.use(_round.turn, item.item, item.target).events[0])
		for e in _round.play(_round.turn, bot.move(_round.told(_round.turn))).events:
			match e.type:
				"bid":
					_bids += 1
					send(e)
				"call":
					send(e)
				"loss":
					health[e.player] = e.health
					send({"type": "shot", "shooter": e.player, "target": e.player, "shell": "live", "sawed": false, "damage": 1, "target_health_after": e.health})
	return turn
