## An adapter for a gamemode played with the gun (gun_mode.gd): what it can change and what it hears.
## Override what you need.
##
## Events are Dictionaries with a "type", the same on every machine:
##   load       {lives, blanks, round_index, final_round: the last of several, last_round: also if it's the only one}
##   shot       {shooter, target, shell, sawed, damage, target_health_after (on_shot only)}
##   item       {user, item, stolen_from, chamber, health, max_health, phone_index, phone_shell,
##              next_socket (the remote, host only: who was up next), next_after (who is now)}
##   discard    {user, item}: got rid of an item without using it (discard.gd)
##   jam        {user, target}
##   round_won  {winner, health, max_health}
## A mutation adds what it knows in annotate(), and every other mutation can read it.
extends "../adapter.gd"


# --- What it changes ---------------------------------------------------------------------------------

## Match settings that suit it, with this many players: {charges, items: [per load, for the game's four repeating loads],
## rounds, without: [item ids that make no sense with it], supply: {item id: how many of it the briefcase holds each
## round}}. The first three are what's recommended, and the host can change them (../match_settings.gd); the others always hold.
func needs(_players := 4) -> Dictionary:
	return {}


## Host: the shells of a new load, before anyone's told. `full` has them all; `sent` is what players get.
func shape_load(_full: Dictionary, _sent: Dictionary) -> void:
	pass


## The one who works out the odds from what players know (shell_tracker.gd), or null for the usual.
func make_tracker():
	return null


## Add to an event what its packet says about this mutation.
func annotate(_event: Dictionary, _packet: Dictionary) -> void:
	pass


## The gun is about to go off. Changing shot.damage changes what it does; multiply, or set it to 0.
func before_shot(_shot: Dictionary) -> void:
	pass


## Rule out items this player can't use now: invalid[id] = true. True if it did.
func restrict_items(_socket: int, _invalid: Array) -> bool:
	return false


## The ids of its own items, which the game has no code for: they come to play_item().
func own_items() -> Array:
	return []


## Runs on every machine, on the user's `interaction` (the game's item script).
func play_item(_interaction: Node, _id: int, _packet: Dictionary) -> void:
	pass


## The ids of the items a player may get rid of, and how that looks.
func discardable() -> Array:
	return []


func play_discard(_interaction: Node, _id: int) -> void:
	pass


# --- What it hears --------------------------------------------------------------------------------------

func on_new_round() -> void:
	pass


func on_load(_event: Dictionary) -> void:
	pass


func on_shot(_event: Dictionary) -> void:
	pass


func on_item(_event: Dictionary) -> void:
	pass


func on_discard(_event: Dictionary) -> void:
	pass


func on_jam(_event: Dictionary) -> void:
	pass


func on_round_won(_event: Dictionary) -> void:
	pass


## A shell left the gun. `cause`: the packet of the shot or the item that did it.
func on_shell_out(_socket: int, _cause: Dictionary) -> void:
	pass
