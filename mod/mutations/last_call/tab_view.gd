## The bar tab on screen: hold Tab during a match, and once more when it's over.
extends CanvasLayer

const Hud = preload("../../sdk/hud.gd")

var last_call # last_call.gd
var _panel: PanelContainer
var _box: VBoxContainer
var _pinned_until := 0.0


func _ready() -> void:
	layer = Hud.LAYER
	add_to_group(Hud.SCREENS)
	_panel = Hud.panel(0.28, 0.24)
	_box = _panel.get_child(0)
	add_child(_panel)


## Show it for a while, Tab or not.
func pin(seconds: float) -> void:
	_pinned_until = Time.get_ticks_msec() / 1000.0 + seconds
	last_call.session.dev.snapshot_tab()


func _process(_delta: float) -> void:
	var wanted := Time.get_ticks_msec() / 1000.0 < _pinned_until or Input.is_physical_key_pressed(KEY_TAB)
	var show: bool = last_call.on and last_call.session.started and wanted
	if show and not _panel.visible:
		_fill()
	_panel.visible = show


func _fill() -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(Hud.label("THE TAB", Hud.SIZE_TITLE, Hud.TITLE))
	var table = last_call.session.table
	for s in last_call.tab.ranking(table.sockets()):
		var you: bool = int(s) == table.local_socket()
		var owed: String = last_call.tab.summary(int(s))
		var line := "%s  —  %s" % ["YOU" if you else String(table.name_of(int(s))).to_upper(), owed if owed != "" else "CLEAN"]
		_box.add_child(Hud.label(line, Hud.SIZE_LINE, Hud.YOU if you else Hud.TEXT))
