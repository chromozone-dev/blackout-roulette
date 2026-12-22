## While the F1 screen is open in a match, the table can't be clicked through it (the game reads
## clicks before any UI does), and the pointer stays visible (the game hides it when it isn't your
## turn). The game's own Esc menu switches off the same raycast.
extends Node

var menu  # rules_menu.gd
var table # sdk/table.gd
var _blocked := false


func _process(_delta: float) -> void:
	var viewing: bool = menu.is_open()
	if not viewing and not _blocked:
		return
	var p = table.props(table.local_socket())
	if p == null:
		return
	if viewing:
		if not _blocked or p.mouse_raycast.getting_selection:
			p.mouse_raycast.SetMouseRaycast(false)
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		var game_menu: bool = p.intermediary.ingame_lobby_ui.viewing_ui
		p.mouse_raycast.SetMouseRaycast(not game_menu)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p.cursor.cursor_visible or game_menu else Input.MOUSE_MODE_HIDDEN
	_blocked = viewing
