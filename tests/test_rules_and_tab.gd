extends "res://tests/test_case.gd"

const Rules = preload("res://mod/mutations/last_call/buckshot/rulebook.gd")
const Options = preload("res://mod/mutations/last_call/options.gd")
const Tab = preload("res://mod/mutations/last_call/tab.gd")
const Drinks = preload("res://mod/mutations/last_call/drinks.gd")
const RulesPage = preload("res://mod/mutations/last_call/rules_page.gd")


func test_every_rule_has_info_and_a_config_in_every_preset() -> void:
	for mode in Options.BOOKS:
		var book = Options.book(mode)
		for p in Rules.PRESETS:
			var cfg: Dictionary = book.preset(p)
			for id in book.ids():
				ok(cfg.has(id), "%s: %s has %s" % [mode, p, id])
				ok(Drinks.is_valid(cfg[id].kind), "%s: %s %s kind" % [mode, p, id])
			eq(cfg.size(), book.ids().size(), "%s: %s has no extra rules" % [mode, p])
		for id in book.ids():
			ok(RulesPage.WHO.has(book.info(id).who) and book.info(id).title != "" and book.info(id).desc != "", "%s: info for %s" % [mode, id])


func test_house_rules_are_on_by_default() -> void:
	var s := Rules.new().standard()
	ok(s.brave_blank.enabled, "brave blank")
	ok(s.bottoms_up.enabled, "beer")
	eq(s.flatline.kind, Drinks.SHOT, "death is a shot")


## About one and a half drinks a round (tools/balance.ps1) leaves room for one big gamble.
func test_only_dying_and_moonshine_cost_a_whole_drink_in_standard() -> void:
	for mode in Options.BOOKS:
		var s: Dictionary = Options.book(mode).standard()
		for id in s:
			ok(s[id].kind == Drinks.SIP or id in ["flatline", "moonshine"], "%s: %s is %s" % [mode, id, s[id].kind])


func test_casual_has_no_chugs_or_shots() -> void:
	for mode in Options.BOOKS:
		var casual: Dictionary = Options.book(mode).casual()
		for id in casual:
			ok(casual[id].kind == Drinks.SIP, "%s: casual %s is %s" % [mode, id, casual[id].kind])


func test_overrides_apply_and_junk_is_ignored() -> void:
	var r := Rules.new().build("standard", {
		"flatline": {"kind": "chug"},
		"last_rites": {"enabled": true, "count": 2},
		"hubris": {"kind": "beer bong", "count": 0},
		"not_a_rule": {"enabled": true},
	})
	eq(r.flatline.kind, "chug", "kind override")
	ok(r.last_rites.enabled, "enabled override")
	eq(r.last_rites.count, 2, "count override")
	eq(r.hubris.kind, "sip", "unknown kind ignored")
	eq(r.hubris.count, 1, "count below 1 ignored")
	ok(not r.has("not_a_rule"), "unknown rule ignored")


func test_labels() -> void:
	eq(Drinks.label("sip", 1), "1 SIP", "one sip")
	eq(Drinks.label("sip", 3), "3 SIPS", "sips")
	eq(Drinks.label("shot", 1), "SHOT", "shot")
	eq(Drinks.label("chug", 2), "CHUG", "a chug is a chug")


func test_tab_adds_up_and_ranks() -> void:
	var t := Tab.new()
	t.add_call({"drinks": [{"socket": 1, "kind": "sip", "count": 2}, {"socket": 2, "kind": "sip", "count": 2}]})
	t.add_call({"drinks": [{"socket": 1, "kind": "chug", "count": 1}]})
	t.add_call({"drinks": [], "handout": {"kind": "sip", "count": 3}})
	eq(t.total(1, "sip"), 2, "sips")
	eq(t.summary(1), "2 SIPS, CHUG", "summary")
	eq(t.summary(3), "", "clean")
	eq(t.ranking([3, 2, 1]), [1, 2, 3], "most calls first")
