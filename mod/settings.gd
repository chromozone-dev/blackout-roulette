## The host's choices, from user://blackout_roulette.json
## (%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.json). Written with the
## defaults the first time the game runs with the mod. Only the host's file matters.
##
##   {
##     "mode": "buckshot",               the gamemode (catalog.gd)
##     "mutations": ["last_call"],       what changes the game (catalog.gd)
##     "recommended_settings": true,     set the match up the way that suits them (ui/lobby_settings.gd)
##     "items": "auto",                  new items: auto (only if everyone has the mod) | on | off
##     "last_call": { ... }              a mutation's own options (its OPTIONS script)
##   }
extends RefCounted

const Roster = preload("sdk/roster.gd")
const Catalog = preload("catalog.gd")

const PATH := "user://blackout_roulette.json"

var mode := Catalog.DEFAULT_MODE
var mutations: Array = Catalog.defaults()
var recommended_settings := true
var items := Roster.AUTO
var in_the_lobby := false # not saved: the recommended ones are in the lobby's own match settings by now
var options := {} # mutation id -> its options object
var error := ""


func _init() -> void:
	for id in Catalog.MUTATIONS:
		var script = Catalog.MUTATIONS[id].get_script_constant_map().get("OPTIONS")
		if script != null:
			options[id] = script.new()


static func load_or_create():
	var s = new()
	if not FileAccess.file_exists(PATH):
		s.save()
		return s
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		s.read(data)
	else:
		s.error = "%s isn't valid JSON; using the defaults" % PATH
	return s


## Anything missing or odd keeps its default.
func read(data: Dictionary) -> void:
	if data.get("mode", null) is String and Catalog.MODES.has(data.mode):
		mode = data.mode
	if data.get("mutations", null) is Array:
		mutations = Catalog.clean(data.mutations)
	if data.get("recommended_settings", null) is bool:
		recommended_settings = data.recommended_settings
	if data.get("items", "") in Roster.MODES:
		items = data.items
	for id in options:
		# Up to 0.5 Last Call's options sat at the top level: they're read from there if that's the case.
		options[id].read(data[id] if data.get(id, null) is Dictionary else data)


func write() -> Dictionary:
	var data := {"mode": mode, "mutations": mutations, "recommended_settings": recommended_settings, "items": items}
	for id in options:
		data[id] = options[id].write()
	return data


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(write(), "  "))


func has_mutation(id: String) -> bool:
	return id in mutations


func toggle_mutation(id: String) -> void:
	mutations = mutations.filter(func(m): return m != id) if id in mutations else Catalog.clean(mutations + [id])
