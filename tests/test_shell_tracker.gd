extends "res://tests/test_case.gd"

const ShellTracker = preload("res://mod/sdk/gun/shell_tracker.gd")


func test_odds_come_from_the_announced_counts() -> void:
	var t := ShellTracker.new()
	t.load_shells(2, 1)
	near(t.p_live(0), 2.0 / 3.0, "2 live 1 blank")
	t.advance("live")
	near(t.p_live(0), 0.5, "after a live comes out")
	t.advance("blank")
	near(t.p_live(0), 1.0, "only a live left")


func test_counting_to_certainty_is_not_checking() -> void:
	var t := ShellTracker.new()
	t.load_shells(1, 0)
	near(t.p_live(0), 1.0, "one live")
	ok(not t.is_informed(0), "no item used")


func test_magnifier_informs_only_its_user() -> void:
	var t := ShellTracker.new()
	t.load_shells(1, 2)
	t.magnify(1, "live")
	ok(t.is_informed(1), "user knows")
	ok(not t.is_informed(0), "others don't")
	near(t.p_live(1), 1.0, "user sees live")
	t.advance("live")
	ok(not t.is_informed(1), "knowledge is about the chambered shell only")


func test_inverter_flips_public_odds_and_what_people_knew() -> void:
	var t := ShellTracker.new()
	t.load_shells(3, 1)
	t.magnify(2, "live")
	t.invert(0)
	near(t.p_live(1), 0.25, "3/4 live becomes 1/4 after an invert")
	eq(t.known[2], "blank", "the magnifier user knows it flipped")
	ok(not t.is_informed(0), "inverting alone tells you nothing")
	ok(t.inverted_by.has(0), "inverter recorded")


func test_an_inverted_shell_comes_off_the_count_as_its_original_type() -> void:
	var t := ShellTracker.new()
	t.load_shells(1, 2)
	t.invert(0)
	t.advance("live") # it was a blank before the invert
	eq(t.lives, 1, "the original live is still in the gun")
	eq(t.blanks, 1, "one blank gone")
	eq(t.inverted_by.size(), 0, "inverter clears with the shell")


func test_burner_phone_knowledge_lands_when_that_shell_is_chambered() -> void:
	var t := ShellTracker.new()
	t.load_shells(3, 3)
	t.phone_call(1, 3, "blank") # third shell from the chamber
	ok(not t.is_informed(1), "not the chambered shell yet")
	t.advance("live")
	ok(not t.is_informed(1), "second shell")
	t.advance("live")
	ok(t.is_informed(1), "third shell is now chambered")
	eq(t.known[1], "blank", "and the phone said blank")
	eq(t.phone_revealers(), [1], "phone user is a revealer for this shell")


func test_a_silent_phone_records_nothing() -> void:
	var t := ShellTracker.new()
	t.load_shells(1, 1)
	t.phone_call(1, -1, "")
	eq(t.phone.size(), 0, "nothing recorded")


func test_a_new_load_forgets_everything() -> void:
	var t := ShellTracker.new()
	t.load_shells(2, 2)
	t.magnify(0, "live")
	t.phone_call(1, 3, "live")
	t.load_shells(1, 1)
	eq(t.known.size(), 0, "known cleared")
	eq(t.phone.size(), 0, "phone cleared")
	eq(t.spent, 0, "spent reset")
