## Hook: a new round, a new load of the gun, and the end of the match.
extends "res://multiplayer/scripts/global scripts/MP_RoundManager.gd"

const Bridge = preload("bridge.gd")


## The host starts a round: charges and item counts are rolled in here.
func MainRoutine_StartRound():
	var session = Bridge.session(self)
	if session != null:
		await session.before_round()
	super()


## The host's shells for this load, before anyone's told.
func GenerateRandomSequence():
	super()
	var gun = Bridge.gun(self)
	if gun != null:
		gun.shape_load(game_state)


## Host: a turn ends.
func UserEndTurn_Packet(from_socket : int = 0, passing_next_turn : bool = false, shotgun_empty : bool = false, user_has_won_game_at_socket : int = -1):
	var gun = Bridge.gun(self)
	if gun != null and gun.session.is_host():
		var end: Dictionary = gun.turn_over(from_socket, passing_next_turn, shotgun_empty)
		passing_next_turn = end.passing
		shotgun_empty = end.empty
	super(from_socket, passing_next_turn, shotgun_empty, user_has_won_game_at_socket)


## Who has the gun next, wherever the game wonders.
func GetNextTurn_Socket(current_turn_socket : int, direction_string : String = "CW"):
	var usual = super(current_turn_socket, direction_string)
	var gun = Bridge.gun(self)
	return gun.next_up(current_turn_socket, usual) if gun != null else usual


func PassTurn(to_socket : int):
	var gun = Bridge.gun(self)
	if gun != null:
		gun.turn_started(to_socket)
	await super(to_socket)


func LoadShotgun():
	var gun = Bridge.gun(self)
	if gun != null:
		gun.load_started()
		if gun.deal():
			return
	await super()


func GameConclusion(packet : Dictionary):
	var session = Bridge.session(self)
	if session != null:
		session.match_ended()
	await super(packet)
