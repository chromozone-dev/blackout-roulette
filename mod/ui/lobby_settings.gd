## Recommended match settings, where the host can see them: while they're in their lobby, this keeps CUSTOMIZE MATCH SETTINGS at
## what suits the gamemode and the mutations they've picked (sdk/match_settings.gd). It uses the game's own way of saving that
## screen, so everyone in the lobby reads that the match is customized, and the game does the rest.
extends Node

const MatchSettings = preload("../sdk/match_settings.gd")
const Catalog = preload("../catalog.gd")

const MANAGER := "standalone managers/match customization"

var mod # blackout_roulette.gd
var _ours := MatchSettings.new()
var _choice := []  # what the host had picked, last time
var _wanted := {}  # and what that asked for
var _missing := false


func _process(_delta: float) -> void:
	if not mod.in_lobby() or not mod.table.is_host() or mod.table.steam().LOBBY_ID == 0:
		return
	var manager = mod.lobby.get_node_or_null(MANAGER)
	if manager == null or manager.get("lobby_ui") == null or not manager.has_method("CheckMatchCustomizationDifferences"):
		if not _missing:
			_missing = true
			mod.log_line("the lobby's match settings changed shape (game update?): the recommended ones are filled in when a match starts")
		return
	keep(manager, mod.settings, mod.table.players_in_lobby(), mod.table.vars())


## `vars`: the game's GlobalVariables.
func keep(manager, settings, players: int, vars) -> void:
	if manager.lobby_ui.ui_parent_match_customization.visible: # they're at it: it saves over whatever we do now
		return
	var on: bool = settings.recommended_settings
	var choice := [on, settings.mode, settings.mutations.duplicate()]
	var wanted := MatchSettings.together(Catalog.needs(settings.mode, settings.mutations, players)) if on else {}
	if choice == _choice and wanted == _wanted:
		return
	var now: Dictionary = vars.stashed_match_customization_dictionary
	vars.stashed_match_customization_dictionary = _ours.put(now if not now.is_empty() else manager.default_customization_dictionary, wanted, choice != _choice)
	_choice = choice
	_wanted = wanted
	settings.in_the_lobby = on
	manager.CheckMatchCustomizationDifferences()
	mod.log_line("match settings: %s" % (MatchSettings.words(wanted).to_lower() if on else "the host's own"))
