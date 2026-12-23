## Last Call's part of the settings file: a preset, the new items to leave out, and per gamemode the
## drink rules changed on top of the preset and its dials (rulebook.gd).
##
##   {
##     "preset": "standard",             casual | standard | degenerate | sober
##     "disabled_items": ["moonshine"],  new items to leave out (keys in bar/items.gd)
##     "buckshot": {
##       "brave_blank_threshold": 0.5,
##       "rules": { "flatline": {"kind": "chug"}, "last_rites": {"enabled": true} }
##     }
##   }
extends RefCounted

const Items = preload("bar/items.gd")
const Rulebook = preload("rulebook.gd")
## Gamemode -> its drink rules.
const BOOKS := {
	"buckshot": preload("buckshot/rulebook.gd"),
	"russian_roulette": preload("russian_roulette/rulebook.gd"),
	"liars_dice": preload("liars_dice/rulebook.gd"),
	"liars_deck": preload("liars_deck/rulebook.gd"),
}

var preset := "standard"
var disabled_items: Array = []
var overrides := {} # gamemode -> {rule: {what's different from the preset}}
var dials := {}     # gamemode -> {dial: value}


func _init() -> void:
	for mode in BOOKS:
		overrides[mode] = {}
		dials[mode] = {}
		for d in book(mode).dials():
			dials[mode][d.id] = d.default


static func book(mode: String) -> Rulebook:
	return BOOKS[mode].new()


func read(data: Dictionary) -> void:
	if data.get("preset", "") in Rulebook.PRESETS:
		preset = data.preset
	if data.get("disabled_items", null) is Array:
		disabled_items = data.disabled_items.filter(func(k): return Items.CATALOG.has(k))
	for mode in BOOKS:
		# Up to 0.5 there was only Buckshot, and no section for it.
		var mine = data.get(mode, data if mode == "buckshot" else null)
		if not mine is Dictionary:
			continue
		for d in dials[mode]:
			var v = mine.get(d)
			if (v is float or v is int) and v >= 0.0 and v < 1.0:
				dials[mode][d] = float(v)
		if mine.get("rules", null) is Dictionary:
			overrides[mode] = mine.rules


func write() -> Dictionary:
	var data := {"preset": preset, "disabled_items": disabled_items}
	for mode in BOOKS:
		data[mode] = dials[mode].duplicate()
		data[mode]["rules"] = overrides[mode]
	return data


func rules(mode: String) -> Dictionary:
	return book(mode).build(preset, overrides[mode])


func set_rules(mode: String, config: Dictionary) -> void:
	overrides[mode] = book(mode).overrides_between(preset, config)


func set_preset(name: String) -> void:
	preset = name
	for mode in overrides: # they were changes to the old one
		overrides[mode] = {}


func tweaked(mode: String) -> bool:
	return not book(mode).overrides_between(preset, rules(mode)).is_empty()


## "standard", or "standard (tweaked)" once the host has changed rules on top of the preset.
func label(mode: String) -> String:
	return preset + (" (tweaked)" if tweaked(mode) else "")


func item_enabled(key: String) -> bool:
	return not key in disabled_items


func toggle_item(key: String) -> void:
	if key in disabled_items:
		disabled_items.erase(key)
	else:
		disabled_items.append(key)
