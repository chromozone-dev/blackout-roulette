## An adapter for Liar's Dice (mode.gd): what a mutation hears at this table. Override what you need.
##
## The loser of a hand takes a live from the shotgun, so what gun_adapter.gd has is there too: on_new_round(),
## on_shot() (shooter and target are the loser), on_round_won(). on_load() comes with every hand, and says nothing
## about it: there's always one live. on_item() comes with everything that's used, and on_dice_item() with what this
## table's own do to the dice, once it's known whose cup it is.
##
## These are rules/round.gd's events, the same on every machine, and nobody's dice are in them until they're shown.
extends "../../sdk/gun/gun_adapter.gd"


## Everyone's shaken: {number, starter, dice: {socket: how many}}. The first of a round is number 1.
func on_hand(_event: Dictionary) -> void:
	pass


## {player, count, face, over: the {count, face} it beat, or {}}
func on_bid(_event: Dictionary) -> void:
	pass


## Someone used one of this table's items: {player, item: its id, target: whose cup it was used at, dice: {socket: how many are
## under it now}}. items/catalog.gd's stirs() says if there are other dice under that cup now.
func on_dice_item(_event: Dictionary) -> void:
	pass


## All dice are on the table and have been counted: {caller, bidder, count, face, cups: {socket: dice}, found: how
## many there were, right: was the caller, losers: [the one who pays]}. The shot comes after this.
func on_call(_event: Dictionary) -> void:
	pass


## Someone left in the middle of a hand, which doesn't count: {player, called_off}
func on_left(_event: Dictionary) -> void:
	pass
