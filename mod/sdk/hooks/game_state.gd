## Hook: makes room for item ids past the game's 10, and lets the gamemode and mutations rule items out,
## for a player or because the briefcase has run out of them. And there may be no briefcase before this load.
extends "res://multiplayer/scripts/global scripts/MP_GameStateManager.gd"

const Bridge = preload("bridge.gd")


## The table's item counts by id, the game's only per-id array of a fixed size: 11 entries (ids 0-10).
func SetupEmptyGlobalItemCount():
	super()
	var gun = Bridge.gun(self)
	while gun != null and global_item_count_on_table_by_id.size() < gun.item_slots():
		global_item_count_on_table_by_id.append(0)


## Host: who gets something from the briefcase. Nobody: straight on to the load.
func GetSocketsToBeginItemGrabbingOn(inventories_cleared : bool = false):
	var gun = Bridge.gun(self)
	return super(inventories_cleared) if gun == null or gun.deals_now() else []


## What a player gets from the briefcase, or null. `incrementing_inventory`: they're taking it now.
func GetItemToGrab(for_user : MP_UserInstanceProperties, incrementing_inventory : bool = false):
	var gun = Bridge.gun(self)
	if gun == null:
		return super(for_user, incrementing_inventory)
	var gone := MAIN_item_resource_array.filter(func(res): return res.distribution_enabled and gun.is_out_of(res.id))
	for res in gone:
		res.distribution_enabled = false
	var id = super(for_user, incrementing_inventory)
	for res in gone:
		res.distribution_enabled = true
	if incrementing_inventory and id != null:
		gun.handed_out(id)
	return id


## One entry per item id: true = can't use it now (also decides what adrenaline can steal).
func GetPropertyInvalidItems(user_properties : MP_UserInstanceProperties):
	var invalid = super(user_properties)
	var gun = Bridge.gun(self)
	if gun != null and invalid is Array:
		gun.restrict_items(user_properties, invalid, _stealable_from.bind(int(user_properties.socket_number)))
	return invalid


## Ids of the items in front of everyone else.
func _stealable_from(socket: int) -> Array:
	var ids := []
	for property in instance_handler.instance_property_array:
		if property.socket_number != socket:
			for slot in MAIN_inventory_by_socket[property.socket_number]:
				if slot != {}:
					ids.append(int(slot.item_id))
	return ids
