extends "res://tests/test_case.gd"

const GameItems = preload("res://mod/sdk/gun/game_items.gd")
const Moonshine = preload("res://mod/mutations/last_call/bar/moonshine.gd")
const Items = preload("res://mod/mutations/last_call/bar/items.gd")
const Courage = preload("res://mod/mutations/last_call/bar/courage.gd")
const Roster = preload("res://mod/sdk/roster.gd")
const Build = preload("res://mod/sdk/build.gd")
const Referee = preload("res://mod/mutations/last_call/buckshot/referee.gd")
const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")
const ItemInstaller = preload("res://mod/sdk/gun/items/installer.gd")
const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const Catalog = preload("res://mod/catalog.gd")
const Options = preload("res://mod/mutations/last_call/options.gd")
const DrinkItem = preload("res://mod/mutations/last_call/bar/drink_item.gd")
const Wav = preload("res://mod/sdk/fx/wav.gd")


func test_moonshine_good_batch_heals_two_up_to_the_cap() -> void:
	eq(Moonshine.outcome(2, 5, 0.1), 2, "+2")
	eq(Moonshine.outcome(4, 5, 0.1), 1, "capped at max")
	eq(Moonshine.outcome(5, 5, 0.49), 0, "already full")


func test_moonshine_bad_batch_never_kills() -> void:
	eq(Moonshine.outcome(3, 5, 0.5), -1, "-1")
	eq(Moonshine.outcome(1, 5, 0.99), 0, "at 1 charge it does nothing")


func test_moonshine_stamps_once() -> void:
	var p := {"packet alias": "interact with item", "item_id": 7}
	ok(Moonshine.is_use_packet(p), "is a moonshine use")
	ok(Moonshine.stamp(p, 2, 4, 0.0), "stamped")
	ok(not Moonshine.stamp(p, 2, 4, 0.9), "second stamp refused")
	eq(Moonshine.delta_of(p), 2, "first roll kept")
	ok(Moonshine.good_of(p), "good batch")
	eq(Moonshine.delta_of({}), 0, "unstamped packet does nothing")
	ok(not Moonshine.is_use_packet({"packet alias": "interact with item", "item_id": 5}), "beer isn't moonshine")


func test_lobby_auto_needs_everyone_on_the_same_version() -> void:
	var members := [100, 200, 300]
	var d := Roster.decide(Roster.AUTO, "0.2.0", 100, members, {200: "0.2.0"})
	ok(not d.everyone, "300 hasn't said hello")
	eq(d.missing, [300], "missing")
	d = Roster.decide(Roster.AUTO, "0.2.0", 100, members, {200: "0.2.0", 300: "0.1.0"})
	ok(not d.everyone, "version mismatch")
	eq(d.mismatched, [300], "mismatched")
	d = Roster.decide(Roster.AUTO, "0.2.0", 100, members, {200: "0.2.0", 300: "0.2.0"})
	ok(d.everyone, "everyone has it")
	ok(Roster.decide(Roster.AUTO, "0.2.0", 100, [100], {}).everyone, "host alone")


func test_lobby_modes_and_bots() -> void:
	ok(Roster.decide(Roster.ON, "1", 1, [1, 2], {}).everyone, "forced on")
	eq(Roster.decide(Roster.ON, "1", 1, [1, 2], {}).missing, [2], "forced on still reports who's missing")
	ok(not Roster.decide(Roster.OFF, "1", 1, [1], {}, true).everyone, "off beats bots")
	ok(Roster.decide(Roster.AUTO, "1", 1234, [], {}, true).everyone, "bot match")


func test_referee_moonshine_is_a_shot_with_the_outcome() -> void:
	var r := Referee.new(Rules.new().standard())
	r.set_players([0, 1, 2])
	var calls := r.handle({"type": "item", "user": 1, "item": 7, "health": 2, "max_health": 4, "moonshine_delta": 2, "moonshine_good": true})
	var c := find(calls, "moonshine")
	ok(not c.is_empty(), "moonshine call")
	eq(drinks_of(c), {1: "shot:1"}, "user takes a shot")
	ok("GAINS 2 CHARGES" in c.detail, c.detail)
	c = find(r.handle({"type": "item", "user": 0, "item": 7, "moonshine_delta": -1}), "moonshine")
	ok("LOSES" in c.detail, c.detail)
	c = find(Referee.new(Rules.new().casual()).handle({"type": "item", "user": 0, "item": 7, "moonshine_delta": 0}), "moonshine")
	eq(drinks_of(c), {0: "sip:2"}, "casual: sips")


## The gamemode can change before a match starts: the items are in by then, and mustn't go in twice.
func test_the_items_install_once_a_match() -> void:
	var session := Node.new()
	var it := ItemInstaller.of(session)
	ok(it.get_parent() == session and ItemInstaller.of(session) == it, "the same one")
	session.free()


## The game looks items up by id: one missing would break the ones after it.
func test_no_gaps_between_ids() -> void:
	var makers := Catalog.MODES.values() + Catalog.MUTATIONS.values()
	var specs := ItemInstaller.specs(makers)
	var ids := range(1, 11).filter(func(i): return i != GameItems.MEDICINE) + specs.map(func(s): return s.id)
	ids.sort()
	eq(ids, range(1, ids.size() + 1), "every id once, none missing")
	eq(ItemInstaller.slots(makers), ids.size() + 1)
	for spec in specs:
		ok(spec.has_all(["key", "name", "description", "per_player", "on_table", "maker"]), "%s has everything" % spec.get("key"))


func test_catalog_ids_are_unique_and_fit_the_slots() -> void:
	var ids := {}
	for key in Items.ORDER:
		var id := int(Items.CATALOG[key].id)
		ok(not ids.has(id), "%s has its own id" % key)
		ids[id] = key
		eq(Items.key_of(id), key, "key_of %d" % id)
		for mode in Options.BOOKS:
			eq(key in Options.book(mode).ids(), key in Options.book(mode).items(), "%s has a drink rule in %s if it's dealt there" % [key, mode])
		ok(id in Items.POURABLE, "%s can be poured out" % key)
		ok(Items.ITEM_HELP.has(key), "%s has menu help" % key)
	eq(Items.CATALOG.size(), Items.ORDER.size(), "every item is in ORDER")
	eq(Items.key_of(5), "", "beer isn't ours")


func test_round_on_the_house_heals_one_up_to_the_cap() -> void:
	eq(Items.house_heal(2, 4), 1, "+1")
	eq(Items.house_heal(4, 4), 0, "already full")
	eq(Items.house_heal(5, 4), 0, "over the cap (moonshine) stays")


func _shot(shooter: int, target: int, shell: String) -> Dictionary:
	return {"packet alias": "shoot user", "shooter_socket_self": shooter, "shooter_socket_target": target, "shooter_shell": shell}


func test_courage_saves_one_self_inflicted_live() -> void:
	var c := Courage.new()
	c.drink(1)
	var p := _shot(1, 2, "live")
	ok(not c.stamp(p), "shooting someone else isn't saved")
	ok(c.has(1), "and keeps the courage")
	p = _shot(1, 1, "blank")
	ok(not c.stamp(p), "a blank needs no saving")
	ok(c.has(1), "and keeps the courage")
	p = _shot(1, 1, "live")
	ok(c.stamp(p), "a live at yourself is saved")
	ok(Courage.saved(p), "the packet says so")
	ok(not c.has(1), "courage spent")
	ok(not c.stamp(p), "stamped once")
	ok(not Courage.saved(_shot(2, 2, "live")), "unstamped packets aren't saved")
	var q := _shot(2, 2, "live")
	ok(not c.stamp(q), "no courage, no save")
	eq(q.get(Courage.PACKET_KEY), false, "but it's stamped, so a second stamp can't change it")


func test_courage_ends_with_the_round() -> void:
	var c := Courage.new()
	c.drink(0)
	c.clear()
	ok(not c.has(0), "gone")
	ok(not c.stamp(_shot(0, 0, "live")), "not saved")


func test_referee_courage_save_replaces_the_hit_rules() -> void:
	var r := Referee.new(Rules.new().build("degenerate", {"first_blood": {"enabled": true}, "took_a_live": {"enabled": true}, "last_rites": {"enabled": true}}))
	r.set_players([0, 1, 2])
	r.handle({"type": "load", "lives": 3, "blanks": 1, "round_index": 0})
	var drink := r.handle({"type": "item", "user": 1, "item": Items.LIQUID_COURAGE, "health": 2, "max_health": 4})
	var c := find(drink, "liquid_courage")
	ok(not c.is_empty(), "announced")
	eq(c.drinks, [], "nobody drinks yet")
	var calls := r.handle({"type": "shot", "shooter": 1, "target": 1, "shell": "live", "saved": true, "target_health_after": 2})
	eq(drinks_of(find(calls, "liquid_courage")), {1: "shot:1"}, "the save costs a shot")
	for rule in ["hubris", "took_a_live", "first_blood", "flatline", "last_rites"]:
		ok(find(calls, rule).is_empty(), "no %s on a save" % rule)
	calls = r.handle({"type": "shot", "shooter": 2, "target": 2, "shell": "live", "target_health_after": 1})
	ok(not find(calls, "first_blood").is_empty(), "the first real hit is still first blood")


func test_referee_round_on_the_house() -> void:
	var r := Referee.new(Rules.new().standard())
	r.set_players([0, 1, 2])
	var c := find(r.handle({"type": "item", "user": 0, "item": Items.ROUND_ON_THE_HOUSE, "health": 2, "max_health": 4}), "round_on_the_house")
	eq(drinks_of(c), {1: "sip:1", 2: "sip:1"}, "everyone else drinks")
	ok("CHARGE BACK" in c.detail, c.detail)
	c = find(r.handle({"type": "item", "user": 0, "item": Items.ROUND_ON_THE_HOUSE, "health": 4, "max_health": 4}), "round_on_the_house")
	ok(not "CHARGE BACK" in c.detail, "full health: " + c.detail)


func test_every_item_has_its_sounds() -> void:
	for key in Items.ORDER:
		var model := String(DrinkItem.SPECS[key].model).get_basename()
		for sound in ["pick_up", "place_down", "use_fp", "use_tp"]:
			var stream = Wav.load_file("res://mod/assets/%s_%s.wav" % [model, sound])
			ok(stream != null, "%s %s loads" % [key, sound])
			if stream != null:
				eq(stream.mix_rate, 44100, "%s %s rate" % [key, sound])
				ok(stream.get_length() > (2.3 if sound.begins_with("use") else 0.4), "%s %s length %.2f" % [key, sound, stream.get_length()])


func test_wav_refuses_what_it_cannot_play() -> void:
	ok(Wav.load_file("res://mod/assets/nope.wav") == null, "missing file")
	ok(Wav.parse(PackedByteArray()) == null, "empty")
	ok(Wav.parse("RIFF....WAVEdata".to_ascii_buffer()) == null, "cut short")


func test_held_lid_comes_off_and_goes_back_on() -> void:
	var a := Animation.new()
	a.length = 2.1
	DrinkItem._unscrew_lid(a, "prop/lid", DrinkItem.TP_LID, 1.68)
	DrinkItem._drain(a, "prop/liquid:fill", DrinkItem.TP_DRAIN, 0.8, 1.68)
	var position := a.find_track("prop/lid:position", Animation.TYPE_VALUE)
	var visible := a.find_track("prop/lid:visible", Animation.TYPE_VALUE)
	var fill := a.find_track("prop/liquid:fill", Animation.TYPE_VALUE)
	eq(a.value_track_interpolate(position, 0.0), Vector3.ZERO, "starts on")
	ok(a.value_track_interpolate(position, 0.3).y > 0.1, "loose")
	eq(a.track_get_key_value(visible, a.track_find_key(visible, 0.9)), false, "gone while drinking")
	eq(a.track_get_key_value(visible, a.track_find_key(visible, 2.0)), true, "back on for the next one")
	eq(a.value_track_interpolate(position, 2.0), Vector3.ZERO, "back in place")
	near(a.value_track_interpolate(fill, 1.5), DrinkItem.DREGS, "empty after the drink")
	near(a.value_track_interpolate(fill, 2.0), 0.8, "full for the next one")


func test_adrenaline_needs_something_it_can_take() -> void:
	var invalid := []
	invalid.resize(16)
	invalid.fill(false)
	invalid[Items.LIQUID_COURAGE] = true
	ok(not GameItems.can_steal([], invalid), "nothing on the table")
	ok(not GameItems.can_steal([Items.LIQUID_COURAGE, 8], invalid), "only a flask we can't use and adrenaline")
	ok(GameItems.can_steal([Items.LIQUID_COURAGE, 5], invalid), "a beer")


func test_only_items_everyone_installed_are_shared() -> void:
	eq(Roster.shared(["a", "b"], {}), ["a", "b"], "nobody else")
	eq(Roster.shared(["a", "b"], {200: ["b", "a"], 300: ["b"]}), ["b"], "one is missing an item")
	eq(Roster.shared(["a"], {200: []}), [], "one has none")


func test_same_version_different_build_keeps_items_off() -> void:
	var d := Roster.decide(Roster.AUTO, "0.4.0 (aaaa)", 100, [100, 200], {200: "0.4.0 (bbbb)"})
	ok(not d.everyone, "off")
	eq(d.mismatched, [200], "says who")


func test_build_fingerprint() -> void:
	var dir := "user://fingerprint_test_%d" % OS.get_process_id() # test runs can overlap
	DirAccess.make_dir_recursive_absolute(dir.path_join("sub"))
	var write := func(path: String, text: String) -> void:
		var f := FileAccess.open(dir.path_join(path), FileAccess.WRITE)
		f.store_string(text)
		f.close()
	write.call("a.gd", "one\ntwo\n")
	write.call("sub/b.wav", "x")
	var first := Build.fingerprint(dir)
	eq(first.length(), 8, "short")
	write.call("a.gd", "one\r\ntwo\r\n")
	eq(Build.fingerprint(dir), first, "line endings don't matter")
	write.call("notes.txt", "x")
	eq(Build.fingerprint(dir), first, "other files don't matter")
	write.call("sub/b.wav", "y")
	ok(Build.fingerprint(dir) != first, "a changed file does")
	for f in ["a.gd", "sub/b.wav", "notes.txt"]:
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir.path_join("sub"))
	DirAccess.remove_absolute(dir)


func test_hands_come_home_after_the_drink() -> void:
	var a := Animation.new()
	a.length = 2.1
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath("../../user hands secondary parent/main parent hand R:visible"))
	a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
	a.track_insert_key(t, 1.41, true)
	a.track_insert_key(t, 1.81, false)
	DrinkItem._bring_hands_home(a)
	eq(a.track_get_key_value(t, a.track_find_key(t, 2.0)), true, "still there")
