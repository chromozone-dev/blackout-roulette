## Blackout Roulette: gamemodes and mutations for Buckshot Roulette multiplayer.
##
## Loaded by the game as an autoload named BlackoutRoulette, through an override.cfg next to
## the game's exe (tools/install.ps1 writes it). On startup it swaps a few of the game's
## multiplayer scripts for subclasses (sdk/hooks) that report what happens at the table. Every match
## gets a session (sdk/session.gd), which runs the gamemode and the mutations from catalog.gd.
##
## This file only starts things and ends them: what a gamemode or a mutation does is in its folder.
extends Node

const VERSION := "0.7.0" # x-release-please-version
const GAME_VERSION := "v2.2.0.6"

const Catalog = preload("catalog.gd")
const Settings = preload("settings.gd")
const Build = preload("sdk/build.gd")
const Table = preload("sdk/table.gd")
const Hud = preload("sdk/hud.gd")
const Session = preload("sdk/session.gd")
const RulesMenu = preload("ui/rules_menu.gd")
const LobbyRow = preload("ui/lobby_row.gd")
const LobbySettings = preload("ui/lobby_settings.gd")
const TableGuard = preload("ui/table_guard.gd")
const Dev = preload("dev/dev.gd")

## Game script -> our subclass of it.
const HOOKS := {
	"res://multiplayer/scripts/MP_PacketManager.gd": "sdk/hooks/packet_manager.gd",
	"res://multiplayer/scripts/user scripts/MP_ShotgunInteraction.gd": "sdk/hooks/shotgun_interaction.gd",
	"res://multiplayer/scripts/user scripts/MP_ItemInteraction.gd": "sdk/hooks/item_interaction.gd",
	"res://multiplayer/scripts/global scripts/MP_RoundManager.gd": "sdk/hooks/round_manager.gd",
	"res://multiplayer/scripts/global scripts/MP_WinManager.gd": "sdk/hooks/win_manager.gd",
	"res://multiplayer/scripts/global scripts/MP_GameStateManager.gd": "sdk/hooks/game_state.gd",
}

const LOG_PATH := "user://blackout_roulette.log"

var base_dir: String = (get_script() as Script).resource_path.get_base_dir()
var build := VERSION # version and fingerprint: must match for what everyone needs the mod for
var args := {}       # --blackout-* on the command line, for testing (dev/dev.gd)
var rng := RandomNumberGenerator.new()
var table: Table
var settings: Settings
var hud: Hud
var rules_menu: RulesMenu
var lobby_settings: LobbySettings
var dev: Dev
var session: Session = null # the match being played
var lobby: Node = null      # the multiplayer lobby's scene while it's open

var _log: FileAccess


func _enter_tree() -> void:
	_log = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	args = Dev.parse_args()
	build = "%s (%s)" % [VERSION, Build.fingerprint(base_dir)]
	log_line("Blackout Roulette %s starting (built for Buckshot Roulette %s)" % [build, GAME_VERSION])
	_install_hooks()


func _ready() -> void:
	table = Table.new(get_tree())
	settings = Settings.load_or_create()
	if settings.error != "":
		log_line(settings.error)
	hud = Hud.new()
	add_child(hud)
	rules_menu = RulesMenu.new()
	rules_menu.version = VERSION
	add_child(rules_menu)
	lobby_settings = LobbySettings.new()
	lobby_settings.mod = self
	add_child(lobby_settings)
	get_tree().node_added.connect(_on_node_added)
	dev = Dev.new()
	dev.mod = self
	add_child(dev)


## F1: the mutations and their rules. In a match, the ones in play (read-only); in the lobby, your
## own to edit.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1):
		return
	if rules_menu.is_open():
		rules_menu.close()
	elif in_match():
		if session.open:
			rules_menu.open_view(session)
		else:
			hud.show_note("No Blackout Roulette rules from the host yet.", 4.0)
	elif in_lobby():
		edit_rules()
	else:
		return # main menu, singleplayer: F1 is the game's
	get_viewport().set_input_as_handled()


func in_match() -> bool:
	return is_instance_valid(session) and table.in_match()


func in_lobby() -> bool:
	return is_instance_valid(lobby) and lobby.is_inside_tree()


func edit_rules() -> void:
	rules_menu.players = table.players_in_lobby()
	rules_menu.open_editor(settings, lobby)


func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root:
		return
	if node.scene_file_path.ends_with("mp_lobby.tscn"):
		lobby = node
		rules_menu.close()
		_add_lobby_row.call_deferred(node)
		# The hint and the editor belong to the lobby: leaving it any way (match, main menu,
		# singleplayer) takes them down.
		node.tree_exiting.connect(_on_lobby_exiting.bind(node), CONNECT_ONE_SHOT)
	elif node.name == "mp_main":
		log_line("multiplayer match scene loaded")
		node.tree_exiting.connect(_clear_screen, CONNECT_ONE_SHOT)
		_clear_screen()
		# Before the scene's own scripts are ready: they ask it things as they start.
		session = Session.new()
		session.setup(self, settings.mode if table.is_host() else Catalog.DEFAULT_MODE, Catalog.MODES, Catalog.MUTATIONS)
		node.add_child.call_deferred(session)
		var guard := TableGuard.new()
		guard.menu = rules_menu
		guard.table = table
		node.add_child.call_deferred(guard)
		dev.on_match(node)


## Going into a match or out of one, any way: nothing of the last screen stays.
func _clear_screen() -> void:
	rules_menu.close()
	hud.set_hint("")
	hud.clear()


func _on_lobby_exiting(which: Node) -> void:
	if lobby != which: # a newer lobby already took over
		return
	lobby = null
	rules_menu.close()
	hud.set_hint("")


## The way in to the rules: a row in the lobby's own menu, or plain text if there's no room for it.
func _add_lobby_row(which: Node) -> void:
	if not is_instance_valid(which) or which != lobby:
		return
	var row := LobbyRow.new()
	if not row.join(which, edit_rules):
		row.free()
		log_line("the lobby's menu changed shape (game update?): F1 hint in the corner instead")
		hud.set_hint("F1  ·  MUTATIONS AND RULES")


func _install_hooks() -> void:
	var installed := 0
	for target in HOOKS:
		var original = load(target)
		if original == null:
			log_line("HOOK FAILED %s: the game doesn't have this script (game update?)" % target)
			continue
		var hook = load(base_dir.path_join(HOOKS[target]))
		if hook == null or not (hook as GDScript).can_instantiate():
			log_line("HOOK FAILED %s: %s didn't compile (see godot.log)" % [target, HOOKS[target]])
			continue
		hook.take_over_path(target)
		installed += 1
	log_line("hooks: %d/%d installed" % [installed, HOOKS.size()])


func log_line(msg: String) -> void:
	print("[BlackoutRoulette] ", msg)
	if _log != null:
		_log.store_line("[%s] %s" % [Time.get_time_string_from_system(), msg])
		_log.flush()
