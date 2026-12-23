extends "res://tests/test_case.gd"
## What players say, in the dealer's box (sdk/voice.gd).

const Voice = preload("res://mod/sdk/voice.gd")
const Bids = preload("res://mod/modes/liars_dice/rules/bids.gd")


class Box:
	extends RefCounted
	var dialogueUI := Label.new()
	var dialogueUI_backdrop := ColorRect.new()
	var rand_pitch_0 := 0.5
	var rand_pitch_1 := 0.6
	var up := ""
	func _init() -> void:
		dialogueUI.position = Vector2(0, 414)
		dialogueUI_backdrop.position = Vector2(468, 424)
	func ShowText_Forever(text: String) -> void: up = text
	func HideText() -> void: up = ""


class Player:
	extends RefCounted
	var dialogue := Box.new()


class Table:
	extends RefCounted
	var player = Player.new()
	func local_socket() -> int: return 2
	func props(socket: int): return player if socket == 2 else null


class Session:
	extends RefCounted
	var table := Table.new()
	var dev = preload("res://tests/test_sdk.gd").FakeDev.new()


func _voice() -> Voice:
	var v := Voice.new()
	v.session = Session.new()
	tree().root.add_child(v)
	return v


func _done(v: Voice, box: Box) -> void:
	box.dialogueUI.free()
	box.dialogueUI_backdrop.free()
	v.free()


func test_it_is_said_above_whats_below_and_the_box_goes_back() -> void:
	var v := _voice()
	var box: Box = v.session.table.player.dialogue
	v.lift = 50.0
	v.say(1, "LIAR.", 0.2)
	await v._wait(0.1)
	eq(box.up, "LIAR.")
	eq([box.dialogueUI.position, box.dialogueUI_backdrop.position], [Vector2(0, 364), Vector2(468, 374)])
	eq(box.rand_pitch_0, Voice.PITCH[1], "in their own voice")
	await v._wait(0.2)
	eq(box.up, "")
	eq([box.dialogueUI.position, box.dialogueUI_backdrop.position], [Vector2(0, 414), Vector2(468, 424)], "the game needs it too")
	_done(v, box)


func test_the_next_one_cuts_in() -> void:
	var v := _voice()
	var box: Box = v.session.table.player.dialogue
	v.say(0, "TWO KINGS.", 0.25)
	await v._wait(0.1)
	v.say(3, "LIAR.", 0.6)
	await v._wait(0.3) # the first would be gone by now
	eq(box.up, "LIAR.", "and the one before doesn't take it away")
	v.hush()
	eq(box.up, "")
	v.say(0, "NEVER.", 1.0)
	v.hush()
	await v._wait(0.1)
	eq(box.up, "", "hushed before it began")
	_done(v, box)


func test_without_a_box_nothing_happens() -> void:
	var v := _voice()
	var box: Box = v.session.table.player.dialogue
	v.session.table.player = null
	await v.say(0, "LIAR.", 5.0)
	v.hush()
	_done(v, box)


func test_what_a_bid_sounds_like() -> void:
	eq([Bids.spoken(4, 5), Bids.spoken(1, 6), Bids.spoken(12, 1)], ["FOUR FIVES.", "ONE SIX.", "TWELVE ONES."])
