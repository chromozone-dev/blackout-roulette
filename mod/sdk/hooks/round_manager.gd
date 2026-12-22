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


func LoadShotgun():
	var gun = Bridge.gun(self)
	if gun != null:
		gun.load_started()
	await super()


func GameConclusion(packet : Dictionary):
	var session = Bridge.session(self)
	if session != null:
		session.match_ended()
	await super(packet)
