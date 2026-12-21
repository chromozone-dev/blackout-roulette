## Hook: a new shotgun load (announced live/blank counts) and the end of the match.
extends "res://multiplayer/scripts/global scripts/MP_RoundManager.gd"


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
