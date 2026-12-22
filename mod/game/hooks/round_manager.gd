## Hook: a new round, a new shotgun load (announced live/blank counts) and the end of the match.
extends "res://multiplayer/scripts/global scripts/MP_RoundManager.gd"


## The host starts a round: charges and item counts are rolled in here.
func MainRoutine_StartRound():
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		await mod.before_round()
	super()


## The host's shells for this load, before anyone's told.
func GenerateRandomSequence():
	super()
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.shape_load(game_state)


func LoadShotgun():
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.report_load()
	await super()


func GameConclusion(packet : Dictionary):
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null:
		mod.on_match_end()
	await super(packet)
