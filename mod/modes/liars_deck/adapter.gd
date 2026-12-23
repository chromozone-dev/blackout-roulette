## An adapter for Liar's Deck (mode.gd): what a mutation hears at this table. Override what you need.
##
## Everyone has their own revolver, and each trigger that's pulled is a shot: gun_adapter.gd's on_new_round(), on_shot()
## and on_round_won() are there too. Shooter and target are the same after a lie or a wrong call. After Chaos or Master
## they aren't, and more than one shot can come from the same hand: the hits after `on_shots`, all at once. There are no
## items.
##
## These are rules/round.gd's events, the same on every machine, and nobody's cards are in them until they're turned over.
extends "../../sdk/gun/gun_adapter.gd"


## New cards for everyone who's in: {number, starter, rank, cards: {socket: how many}, clicks: {socket: how often their
## gun has clicked since it was loaded}}. The first of a round is number 1.
func on_hand(_event: Dictionary) -> void:
	pass


## {player, count, which, left: how many cards they still have}
func on_play(_event: Dictionary) -> void:
	pass


## The last cards are turned over: {caller, player: whose they are, count, rank, cards, verdict: rules/hand.gd's TRUE, LIE,
## CHAOS or MASTER, shooters: who pulls a trigger now, aiming: at someone else}. The shots come after this.
func on_call(_event: Dictionary) -> void:
	pass


## Everyone who has a shot has picked who it's for, and the guns are about to go off: {shots: [{shooter, target, live,
## one_in: it was one in this many}]}. The same shots then come one by one in on_shot(), with what they did.
func on_shots(_event: Dictionary) -> void:
	pass


## Someone left in the middle of a hand, which doesn't count: {player, called_off}
func on_left(_event: Dictionary) -> void:
	pass
