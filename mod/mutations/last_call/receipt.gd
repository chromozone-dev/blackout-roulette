## Who drinks: printed on a strip of receipt that comes up from the bottom of the screen, one call after the other. Once
## everyone's had time to read the last one it's torn off. Never takes the mouse.
extends CanvasLayer

const Hud = preload("../../sdk/hud.gd")
const Layers = preload("../../sdk/fx/sound_layers.gd")
const Paper = preload("paper.gd")

const WIDE := 218.0
const LEFT := 12.0
const LONGEST := 330.0   # of the strip: what's above is torn off

## Seconds.
const PRINTING := 0.55
const NEXT := 1.3        # until another can follow
const READ := 3.6        # and until it's gone, a bit more for every line
const PER_LINE := 0.5
const FEED := 5.0        # pixels at a time

const PUNCH := "res://audio/signature machine letter punch.ogg"
const KEY := "res://audio/signature machine key press.ogg"
const SLIDE := "res://multiplayer/audio/item audio/mp_place down item id 4 cigarettes.ogg"
const SOUNDS := {
	"line": [[0.0, KEY, 0.0, 0.05, 1.7, -13.0], [0.0, SLIDE, 0.05, 0.05, 1.7, -9.0]],
	"done": [[0.0, PUNCH, 0.0, 0.0, 1.15, -9.0]],
	"tear": [[0.0, SLIDE, 0.02, 0.14, 1.75, 1.0]],
}

var session
var _queue: Array = []
var _busy := false
var _strip: Control      # its top left corner is at the bottom of the screen
var _calls: Array[Paper] = []
var _streams := {}


func _init(with_session) -> void:
	session = with_session
	layer = Hud.LAYER
	add_to_group(Hud.SCREENS)
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_strip)
	_streams = Layers.load_all(SOUNDS, session.path("assets"))


## {id, title, detail, entries: [[who, what, it's you]]}
func print_call(call: Dictionary) -> void:
	_queue.append(call)
	if not _busy:
		_print_all()


func _print_all() -> void:
	_busy = true
	while not _queue.is_empty():
		var call: Dictionary = _queue.pop_front()
		await _print(call)
		session.hud.card_shown.emit(String(call.get("id", "")))
		await _wait(NEXT)
		var left: float = READ - NEXT + PER_LINE * call.entries.size()
		while left > 0.0 and _queue.is_empty():
			await _wait(0.1)
			left -= 0.1
	await _tear_off()
	_busy = false
	if not _queue.is_empty():
		_print_all()


func _print(call: Dictionary) -> void:
	var paper := _typeset(call, _calls.is_empty())
	var high := paper.size.y
	_calls.append(paper)
	_strip.add_child(paper)
	paper.position = Vector2(LEFT, 0)
	var from := {}
	for p in _calls:
		from[p] = p.position.y
	var t := create_tween()
	t.tween_method(func(up: float):
		var fed := minf(snappedf(up, FEED), high)
		for p in from:
			if is_instance_valid(p) and p.position.y != from[p] - fed:
				p.position.y = from[p] - fed
				if p == paper and int(fed / FEED) % 4 == 0:
					_play("line"), 0.0, high, PRINTING)
	await t.finished
	_play("done")
	while _calls.size() > 1 and -_calls[0].position.y > LONGEST:
		_calls.pop_front().queue_free()


func _typeset(call: Dictionary, first: bool) -> Paper:
	var p := Paper.new(WIDE, session.path("assets"))
	p.goes_on = not first
	var y := p.words(call.title, 21, 10.0 if first else p.line(0.0) + 1)
	if String(call.detail) != "":
		y = p.words(call.detail, 12, y + 2, Paper.FAINT)
	y += 7
	for e in call.entries:
		y = p.entry(e[0], e[1], 16, y, e[2])
	p.size.y = ceilf((y + 7) / FEED) * FEED
	return p


func _tear_off() -> void:
	if _calls.is_empty():
		return
	_play("tear")
	var t := create_tween().set_parallel()
	for p in _calls:
		t.tween_property(p, "position:y", p.position.y + LONGEST + p.size.y, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	for p in _calls:
		p.queue_free()
	_calls.clear()


func _play(what: String) -> void:
	if not _streams.is_empty():
		Layers.play(self, _streams, SOUNDS[what], 0.0, &"Master", randf_range(0.97, 1.03))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout
