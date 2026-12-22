## One of our drinks being drunk or poured out, on one machine: waits for the game to start its
## animation and does what goes with it. Lives on the player using it, for as long as that takes.
extends Node

const Items = preload("items.gd")
const PourAnim = preload("pour_anim.gd")

## Into the use animation: when the charges show (the drink comes down) and when the beer's
## sound is cut, before its shotgun rack (only if an item's own sound didn't load).
const EFFECT_AT := 1.4
const SOUND_UNTIL := 1.95

var _interaction # the game's MP_ItemInteraction
var _dev


static func on(interaction: Node, dev: Node):
	var d = new()
	d._interaction = interaction
	d._dev = dev
	interaction.add_child(d)
	return d


## `delta`: the change in charges, already made, to show.
func drink(id: int, delta: int) -> void:
	var p = _interaction.properties
	await _until_playing(id)
	_dev.debug_snapshots("%s_%s" % [Items.key_of(id), p.user_name], range(23).map(func(i): return i * 0.1))
	await get_tree().create_timer(EFFECT_AT, false).timeout
	if delta != 0:
		if delta > 0:
			p.health_counter.healing_health = true
		p.health_counter.UpdateDisplay()
	await get_tree().create_timer(SOUND_UNTIL - EFFECT_AT, false).timeout
	if not _speaker().stream is AudioStreamWAV: # ours are; the beer's is an Ogg
		_speaker().stop()
	queue_free()


## No effect to apply: the game takes the item off the table and picks it up as usual, then plays
## "use item id <active_id>", so point that at the pour animation once the pickup (which needs the
## real id) has started.
func pour_out(id: int, sound: AudioStream) -> void:
	var p = _interaction.properties
	await get_tree().process_frame
	_interaction.active_id = PourAnim.ID_BASE + id
	await _until_playing(_interaction.active_id)
	_dev.debug_snapshots("pour%d_%s_%s" % [id, "fp" if p.is_active else "tp", p.user_name], range(12).map(func(i): return i * 0.2))
	_speaker().stream = sound
	if sound != null:
		_speaker().play()
	queue_free()


func _until_playing(id: int) -> void:
	var first_person: bool = _interaction.properties.is_active
	var animator: AnimationPlayer = _interaction.animator_items_firstperson if first_person else _interaction.animator_items_thirdperson
	var anim := (PourAnim.FP_ANIM if first_person else PourAnim.TP_ANIM) % id
	var waited := 0.0
	while animator.current_animation != anim and waited < 4.0:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _speaker():
	var p = _interaction.properties
	return p.item_manager.speaker_fp_initial_interaction if p.is_active else p.item_manager.speaker_tp_initial_interaction
