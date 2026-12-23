## Every gamemode and mutation there is. This list and the folders it points to are all it takes to
## add one (docs/sdk.md); nothing in sdk/ or ui/ knows them by name.
extends RefCounted

const MODES := {
	"buckshot": preload("modes/buckshot/mode.gd"),
	"russian_roulette": preload("modes/russian_roulette/mode.gd"),
	"liars_dice": preload("modes/liars_dice/mode.gd"),
	"liars_deck": preload("modes/liars_deck/mode.gd"),
}
const DEFAULT_MODE := "buckshot" # and what's played when not everyone has the mod

## In display order.
const MUTATIONS := {
	"last_call": preload("mutations/last_call/last_call.gd"),
	"double_barrel": preload("mutations/double_barrel/double_barrel.gd"),
}


static func info(id: String) -> Dictionary:
	return MUTATIONS[id].INFO


static func defaults() -> Array:
	return MUTATIONS.keys().filter(func(id): return info(id).default)


## Known ids only, once each, in display order (settings files can hold anything).
static func clean(ids) -> Array:
	return MUTATIONS.keys().filter(func(id): return id in ids) if ids is Array else defaults()


static func supports(id: String, mode: String) -> bool:
	return MUTATIONS[id].ADAPTERS.has(mode)


## What a gamemode's recommended match settings fill in, for the menu ("" if nothing).
static func mode_recommended_text(mode: String) -> String:
	return MODES[mode].new().needs().get("text", "")


## What a mutation's recommended match settings fill in, for the menu ("" if nothing).
static func recommended_text(id: String, mode: String) -> String:
	return MUTATIONS[id].ADAPTERS[mode].new().needs().get("text", "") if supports(id, mode) else ""
