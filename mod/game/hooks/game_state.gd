## Hook: makes room for our item ids past the game's 10 (core/items.gd), and greys out Liquid
## Courage for a player who's already drunk one this round.
extends "res://multiplayer/scripts/global scripts/MP_GameStateManager.gd"

const Items = preload("../../core/items.gd")


## The table's item counts by id: the game makes 11 entries (ids 0-10).
func SetupEmptyGlobalItemCount():
	super()
	while global_item_count_on_table_by_id.size() < Items.SLOTS:
		global_item_count_on_table_by_id.append(0)


## One entry per item id: true = can't use it now (also decides what adrenaline can steal).
func GetPropertyInvalidItems(user_properties : MP_UserInstanceProperties):
	var invalid = super(user_properties)
	var mod = get_node_or_null("/root/BlackoutRoulette")
	if mod != null and invalid is Array and invalid.size() > Items.LIQUID_COURAGE:
		if mod.courage.has(int(user_properties.socket_number)):
			invalid[Items.LIQUID_COURAGE] = true
	return invalid
