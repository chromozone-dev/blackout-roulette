extends "res://tests/test_case.gd"

const Session = preload("res://mod/sdk/session.gd")
const Mutation = preload("res://mod/sdk/mutation.gd")
const GunAdapter = preload("res://mod/sdk/gun/gun_adapter.gd")
const Buckshot = preload("res://mod/modes/buckshot/mode.gd")
const Discard = preload("res://mod/sdk/gun/discard.gd")


## What a session needs from the mod and the game, and no more.
class FakeTable:
	extends RefCounted
	var host := true
	var round_no := 0
	var gs = null
	func is_host() -> bool: return host
	func in_match() -> bool: return true
	func menu_open() -> bool: return false
	func round_index() -> int: return round_no
	func is_final_round() -> bool: return false
	func is_last_round() -> bool: return false
	func visible_counts() -> Array[int]: return [1, 2]
	func props(_socket: int): return null
	func packets(): return null
	func all_props() -> Array: return []
	func local_socket() -> int: return 0
	func game_state(): return gs
	func name_of(socket: int) -> String: return "P%d" % socket
	func vars() -> Dictionary: return {"mp_debugging": false, "active_match_customization_dictionary": {}}
	func steam() -> Dictionary: return {"LOBBY_MEMBERS": [{"steam_id": 1}, {"steam_id": 2}], "HOST_ID": 1, "STEAM_ID": 1 if host else 2}


class FakeScreen:
	extends RefCounted
	var cards := []
	var notes := []
	func show_card(card: Dictionary) -> void: cards.append(card)
	func show_note(text: String, _seconds := 0.0) -> void: notes.append(text)
	func drop_note(_text: String) -> void: pass
	func lift_notes(_pixels: float) -> void: pass


class FakeDev:
	extends RefCounted
	func touch() -> void: pass
	func load_snapshots(_n: int) -> void: pass
	func debug_snapshots(_name: String, _at: Array) -> void: pass
	func gun_snapshots(_name: String, _at: Array) -> void: pass


class FakeMenu:
	extends RefCounted
	var open := false
	func is_open() -> bool: return open


class FakeSettings:
	extends RefCounted
	var mutations := ["loud", "strict"]
	var items := "auto"
	var recommended_settings := true
	var in_the_lobby := false
	var options := {}


class FakeMod:
	extends RefCounted
	const VERSION := "1"
	var build := "1 (a)"
	var base_dir := "res://mod"
	var args := {}
	var rng := RandomNumberGenerator.new()
	var table = FakeTable.new()
	var settings = FakeSettings.new()
	var hud := FakeScreen.new()
	var dev := FakeDev.new()
	var rules_menu := FakeMenu.new()
	func log_line(_msg: String) -> void: pass


class LoudAdapter:
	extends GunAdapter
	var heard := []
	func enter() -> void: heard.append("enter")
	func leave() -> void: heard.append("leave")
	func on_new_round() -> void: heard.append("round")
	func on_load(e: Dictionary) -> void: heard.append("load %d/%d" % [e.lives, e.blanks])
	func before_shot(shot: Dictionary) -> void: shot.damage *= 2
	func on_shot(e: Dictionary) -> void: heard.append("shot %s" % e.get("mark", ""))
	func on_discard(e: Dictionary) -> void: heard.append("discard %d" % e.item)
	func on_item(e: Dictionary) -> void: heard.append("item %d" % e.item)
	func discardable() -> Array: return [5]
	func own_items() -> Array: return [11]
	func play_item(_i: Node, id: int, _p: Dictionary) -> void: heard.append("plays %d" % id)
	func play_discard(_i: Node, id: int) -> void: heard.append("discards %d" % id)


class Loud:
	extends Mutation
	const INFO := {"id": "loud", "title": "LOUD", "default": true, "everyone": false, "about": ""}
	const ADAPTERS := {"buckshot": LoudAdapter}
	var got := []
	func share() -> Dictionary: return {"volume": 11}
	func take(shared: Dictionary) -> void: got.append(shared)
	func receive(alias: String, payload: Dictionary) -> void: got.append([alias, payload])
	func banner() -> Dictionary: return {"tag": "VERY", "lines": ["HELLO"]}


class StrictAdapter:
	extends GunAdapter
	func annotate(event: Dictionary, packet: Dictionary) -> void: event["mark"] = packet.get("mark", "")
	func before_shot(shot: Dictionary) -> void: shot.damage = 0


class Strict:
	extends Mutation
	const INFO := {"id": "strict", "title": "STRICT", "default": false, "everyone": true, "about": ""}
	const ADAPTERS := {"buckshot": StrictAdapter}


class Elsewhere:
	extends Mutation
	const INFO := {"id": "elsewhere", "title": "", "default": true, "everyone": false, "about": ""}
	const ADAPTERS := {"dice": LoudAdapter}


func session(host := true) -> Session:
	var mod := FakeMod.new()
	mod.table.host = host
	var s := Session.new()
	s.setup(mod, "buckshot", {"buckshot": Buckshot}, {"loud": Loud, "strict": Strict, "elsewhere": Elsewhere})
	return s


## Leaving the scene is what lets go of everything; these never enter one.
func done(s: Session) -> void:
	s._exit_tree()
	s.free()


func heard(s: Session) -> Array:
	return s.mutation("loud").adapter.heard


func test_only_mutations_with_an_adapter_for_the_mode_join() -> void:
	var s := session()
	eq(s.mutations.map(func(m): return m.id), ["loud", "strict"], "elsewhere has none for Buckshot")
	done(s)


func test_what_needs_everyone_waits_for_everyone() -> void:
	var s := session()
	s.update()
	eq(s.playing_ids(), ["loud"], "player 2 hasn't said they have the mod")
	s.receive({"packet alias": "ack", "mode": "buckshot", "steam_id": 2, "build": "1 (b)"}, 2)
	eq(s.playing_ids(), ["loud"], "or has another build")
	s.receive({"packet alias": "ack", "mode": "buckshot", "steam_id": 2, "build": "1 (a)"}, 3)
	eq(s.playing_ids(), ["loud"], "someone else can't say it for them")
	s.receive({"packet alias": "ack", "mode": "buckshot", "steam_id": 2, "build": "1 (a)", "reports": {"strict": {"ok": 1}}}, 2)
	eq(s.playing_ids(), ["loud", "strict"], "now they have")
	eq(s.reports("strict"), {2: {"ok": 1}}, "and what they reported is there")
	eq(heard(s), ["enter"], "entered once")
	done(s)


func test_nothing_changes_once_the_first_round_starts() -> void:
	var s := session()
	s._settled = true
	s.update()
	eq(s.playing_ids(), [], "settled")
	done(s)


func test_events_reach_only_whats_in_play() -> void:
	var s := session()
	var mode = s.mode
	mode.load_started()
	eq(heard(s), [], "off: hears nothing")
	s.update()
	mode.load_started()
	s.table.round_no = 1
	mode.load_started()
	eq(heard(s), ["enter", "load 1/2", "round", "load 1/2"], "a load, then a new round")
	var shot: Dictionary = mode.shot_fired(0, 1, "live", 1, {"mark": "x"})
	eq([shot.damage, shot.sawed, shot.has("mark")], [2, false, false], "Strict has no say")
	done(s)


func test_mutations_combine() -> void:
	var s := session()
	s.settings.items = "on" # the host swears everyone has it
	s.update()
	var shot: Dictionary = s.mode.shot_fired(0, 1, "live", 2, {"mark": "x"})
	eq([shot.damage, shot.sawed], [0, true], "both had their say")
	s.mode.shot_landed(shot)
	eq(heard(s)[-1], "shot x", "one reads what the other added")
	done(s)


func test_getting_rid_of_an_item_isnt_using_it() -> void:
	var s := session()
	s.update()
	var packet := {"socket_number": 1, "item_id": 5, Discard.PACKET_KEY: true}
	s.mode.item_used(null, packet)
	ok(s.mode.play_item(null, 5, packet), "the mutation shows it")
	ok(not s.mode.play_item(null, 5, {}), "using a beer is the game's")
	ok(s.mode.play_item(null, 11, {}), "its own item isn't")
	eq(heard(s), ["enter", "discard 5", "discards 5", "plays 11"], "never heard as an item")
	done(s)


func test_clients_follow_the_host() -> void:
	var s := session(false)
	s.receive({"packet alias": "mutation", "mutation": "loud", "about": "x", "payload": {}})
	eq(s.mutation("loud").got, [], "not in play yet")
	s.receive({"packet alias": "state", "mutations": ["loud", "from the future"], "shared": {"loud": {"volume": 11}}, "acked": [2], "open": true})
	eq(s.playing_ids(), ["loud"], "in play")
	eq(s.hud.cards[0].detail, "BLACKOUT ROULETTE · VERY\nHELLO", "announced")
	s.receive({"packet alias": "mutation", "mutation": "loud", "about": "x", "payload": {"a": 1}})
	eq(s.mutation("loud").got, [{"volume": 11}, ["x", {"a": 1}]], "it got the host's word, then a message")
	s.receive({"packet alias": "state", "mutations": [], "open": true})
	eq([heard(s), s.hud.cards.size()], [["enter", "leave"], 1], "and out again")
	s.receive({"packet alias": "state", "mutations": 3, "shared": "?", "acked": null})
	eq(s.playing_ids(), [], "nonsense is nothing")
	done(s)


## The kit and the screens stay clear of what's built on them: no gamemode or mutation by name.
func test_the_sdk_knows_nobody() -> void:
	var names: Array = preload("res://mod/catalog.gd").MUTATIONS.keys()
	for dir in ["res://mod/sdk", "res://mod/sdk/gun", "res://mod/sdk/gun/items", "res://mod/sdk/gun/revolver", "res://mod/sdk/hooks", "res://mod/sdk/fx", "res://mod/ui"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			for line in FileAccess.get_file_as_string(dir.path_join(file)).split("\n"):
				if line.strip_edges().begins_with("#"):
					continue
				ok(not "mutations/" in line and not "modes/" in line, "%s: %s" % [file, line])
				for id in names:
					ok(not '"%s"' % id in line and not id + "." in line, "%s: %s" % [file, line])


## Godot 4.1 crashes at the next play() if an animation goes while an animator still points at it.
func test_an_animator_lets_go_of_an_animation_before_it_is_swapped() -> void:
	var OwnLibrary = preload("res://mod/sdk/fx/own_library.gd")
	var player := AnimationPlayer.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	var shared := AnimationLibrary.new()
	var first := Animation.new()
	var second := Animation.new()
	shared.add_animation("kick", first)
	player.add_animation_library("", shared)
	var undo := []
	var own = OwnLibrary.give(player, undo)
	player.play("kick")
	own.animation_removed.connect(func(_name): eq(player.current_animation, "", "it has let go"))
	OwnLibrary.replace(player, "kick", second)
	eq(player.get_animation("kick"), second, "swapped")
	eq(shared.get_animation("kick"), first, "for this player only")
	undo[0].call()
	eq(player.get_animation("kick"), first, "and put back")
	player.free()


## The game's own class names (v2.2.0.6), less the ones that start with MP_. In a type they win over a const of ours with
## the same name, and the script won't load. Only in the game: nothing here knows them.
const TAKEN := "Achievement AmountResource Amounts BlinkerBranch Blockout Board BpmLight BriefcaseMachine BurnerPhone " \
	+ "ButtonClass ButtonClass_Main CRT CameraManager CameraShaker CameraSocket Checkmark Colorblind CompartmentManager " \
	+ "ControllerManager CrtButton CrtIcon CursorManager DealerIntelligence DeathManager Debug DecisionTextManager " \
	+ "DefibBlade DefibCutter DescriptionManager Dialogue DialogueEnding DotFix EndingManager Endless ExitManager " \
	+ "FilterController GameOverManager GridIndicator HandManager HandcuffManager HealthCounter Heaven " \
	+ "InteractionBranch InteractionManager IntroManager ItemInteraction ItemManager ItemProperties ItemResource " \
	+ "LobbyController LobbyManager LocalizationManager Medicine MemberChecker MenuManager MouseRaycast MusicManager " \
	+ "ObjectShaker OptionsManager PacketManager PartitionBranch PermissionManager PickupIndicator PipelineManager " \
	+ "Player PlayerCameraTest PlayerData RebindBranch Rebinding ResetManager RoundBatch RoundClass RoundManager " \
	+ "SaveFileManager SegmentManager ShellClass ShellDropManager ShellEjectManager ShellExamine ShellLoader " \
	+ "ShellSpawner ShotgunShooting SignButton Signature SmokeController SpeakerController SpeakerController3D Statue " \
	+ "TempDeathScreen TextFire TextInteraction TextShaker TimeScaleManager TrackInstance TypingManager Unlocker " \
	+ "VisibilityPipe"


func scripts(folder: String) -> Array:
	var out := Array(DirAccess.get_files_at(folder)).filter(func(f): return f.ends_with(".gd")).map(func(f): return folder.path_join(f))
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(scripts(folder.path_join(sub)))
	return out


func test_no_name_of_ours_is_the_games() -> void:
	var taken := TAKEN.split(" ")
	var ours := RegEx.create_from_string("(?m)^(?:const|enum|class) (\\w+)")
	for path in scripts("res://mod"):
		for m in ours.search_all(FileAccess.get_file_as_string(path)):
			ok(not m.get_string(1) in taken and not m.get_string(1).begins_with("MP_"), "%s: %s is one of the game's" % [path, m.get_string(1)])
