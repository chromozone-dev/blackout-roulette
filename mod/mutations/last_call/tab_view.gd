## The bar tab on screen, as the bar prints it: hold Tab during a match, and once more when it's over.
extends CanvasLayer

const Hud = preload("../../sdk/hud.gd")
const Drinks = preload("drinks.gd")
const Paper = preload("paper.gd")

const WIDE := 336.0
const DARK := Color(0, 0, 0, 0.45)
const TILT := -0.012

var last_call # last_call.gd
var _dark := ColorRect.new()
var _paper: Paper
var _pinned_until := 0.0


func _ready() -> void:
	layer = Hud.LAYER + 1 # over a receipt
	add_to_group(Hud.SCREENS)
	_dark.color = DARK
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.hide()
	add_child(_dark)
	if last_call.session.args.has("tab"): # testing: =40, after so many seconds
		last_call.session.later(float(last_call.session.args.tab), pin.bind(4.0))


## Show it for a while, Tab or not.
func pin(seconds: float) -> void:
	_pinned_until = Time.get_ticks_msec() / 1000.0 + seconds
	last_call.session.dev.snapshot_tab()


func _process(_delta: float) -> void:
	var wanted := Time.get_ticks_msec() / 1000.0 < _pinned_until or Input.is_physical_key_pressed(KEY_TAB)
	var show: bool = last_call.on and last_call.session.started and wanted
	if show and not _dark.visible:
		_print()
	_dark.visible = show


func _print() -> void:
	if _paper != null:
		_paper.queue_free()
	_paper = Paper.new(WIDE, last_call.session.path("assets"))
	_paper.torn_below = true
	var table = last_call.session.table
	var sockets: Array = table.sockets()
	var y := _paper.words("LAST CALL", 32, 16.0)
	y = _paper.words("TABLE FOR %d" % sockets.size(), 13, y)
	y = _paper.line(y) + 8
	for s in last_call.tab.ranking(sockets):
		var you: bool = int(s) == table.local_socket()
		var owed: String = last_call.tab.summary(int(s))
		y = _paper.entry("YOU" if you else String(table.name_of(int(s))).to_upper(), owed if owed != "" else "CLEAN", 17, y, you) + 7
	y = _paper.line(y) + 4
	y = _paper.entry("TOTAL", _total(sockets), 17, y) + 8
	y = _paper.words("NO REFUNDS. DRINK WATER.", 13, y)
	_paper.size.y = y + 20
	_paper.pivot_offset = _paper.size / 2
	_paper.rotation = TILT
	_dark.add_child(_paper)
	_paper.position = ((_dark.size - _paper.size) / 2).round()


func _total(sockets: Array) -> String:
	var all := []
	for kind in Drinks.KINDS:
		var n: int = sockets.reduce(func(sum, s): return sum + last_call.tab.total(int(s), kind), 0)
		if n > 0:
			all.append(Drinks.label(kind, n) if kind in Drinks.COUNTED or n == 1 else "%s x%d" % [Drinks.label(kind, 1), n])
	return ", ".join(all) if not all.is_empty() else "NOTHING"
