## The host's rules, from user://blackout_roulette.json
## (%APPDATA%\Godot\app_userdata\Buckshot Roulette\blackout_roulette.json). Written with the
## defaults the first time the game runs with the mod. Only the host's file matters.
##
##   {
##     "preset": "standard",            casual | standard | degenerate | sober
##     "brave_blank_threshold": 0.5,     Brave Blank needs the odds of a live above this
##     "items": "auto",                  Moonshine: auto (only if everyone has the mod) | on | off
##     "rules": { "flatline": {"kind": "chug"}, "last_rites": {"enabled": true} }
##   }
extends RefCounted

const Rules = preload("../core/rules.gd")
const Lobby = preload("../core/lobby.gd")

const PATH := "user://blackout_roulette.json"

var preset := "standard"
var brave_blank_threshold := 0.5
var items := Lobby.AUTO
var overrides := {}
var error := ""


static func load_or_create():
	var s = new()
	if not FileAccess.file_exists(PATH):
		s.save()
		return s
	var text := FileAccess.get_file_as_string(PATH)
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		s.error = "%s isn't valid JSON; using Standard rules" % PATH
		return s
	if data.get("preset", "") in Rules.PRESETS:
		s.preset = data.preset
	var t = data.get("brave_blank_threshold", 0.5)
	if (t is float or t is int) and t >= 0.0 and t < 1.0:
		s.brave_blank_threshold = float(t)
	if data.get("items", "") in Lobby.MODES:
		s.items = data.items
	if data.get("rules", null) is Dictionary:
		s.overrides = data.rules
	return s


func rules() -> Dictionary:
	return Rules.build(preset, overrides)


## "standard", or "standard (tweaked)" once the host has changed rules on top of the preset.
func label() -> String:
	return preset + (" (tweaked)" if not Rules.overrides_between(preset, rules()).is_empty() else "")


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"preset": preset,
		"brave_blank_threshold": brave_blank_threshold,
		"items": items,
		"rules": overrides,
	}, "  "))
