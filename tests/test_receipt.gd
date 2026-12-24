## What the bar prints: who drinks (receipt.gd) and the tab (tab_view.gd), on paper.gd.
extends "res://tests/test_case.gd"

const Paper = preload("res://mod/mutations/last_call/paper.gd")
const Receipt = preload("res://mod/mutations/last_call/receipt.gd")


class FakeSession:
	extends RefCounted
	func path(file: String) -> String: return ProjectSettings.globalize_path("res://mod").path_join(file)


func labels(paper: Paper) -> Array:
	return paper.get_children().filter(func(n): return n is Label).map(func(l): return l.text)


func test_dots_fill_the_line() -> void:
	var wide := Paper._wide("RAM .......... 4 SIPS", 16)
	var line := Paper.dotted("RAM", "4 SIPS", wide, 16)
	ok(line.begins_with("RAM ..") and line.ends_with(". 4 SIPS"), line)
	ok(Paper._wide(line, 16) <= wide, "and stay on it")
	eq(Paper.dotted("SOMEBODY HANDS OUT", "4 SIPS", 60.0, 16), "", "no room")


func test_what_does_not_fit_takes_two_lines() -> void:
	var r := Receipt.new(FakeSession.new())
	var call := func(who: String) -> Dictionary: return {"id": "x", "title": "THE POT", "detail": "", "entries": [[who, "4 SIPS", false]]}
	var short: Paper = r._typeset(call.call("RAM"), true)
	var long: Paper = r._typeset(call.call("A VERY LONG STEAM NAME HANDS OUT"), true)
	eq(labels(short).size(), 2, str(labels(short)))
	eq(labels(long).slice(1), ["A VERY LONG STEAM NAME HANDS OUT", "4 SIPS"])
	ok(long.size.y > short.size.y, "so there's more paper")
	for p in [short, long]:
		ok(is_equal_approx(fmod(p.size.y, Receipt.FEED), 0.0), "it comes out whole")
		for l in p.get_children():
			ok(l.position.y + l.size.y <= p.size.y or l is Label, "inside it")
		p.free()
	r.free()


func test_the_next_call_goes_on_where_the_last_one_ended() -> void:
	var r := Receipt.new(FakeSession.new())
	var call := {"id": "x", "title": "FLATLINE", "detail": "BOOM.", "entries": [["YOU", "SHOT", true]]}
	var first: Paper = r._typeset(call, true)
	var second: Paper = r._typeset(call, false)
	eq([first.goes_on, second.goes_on], [false, true])
	ok(String(labels(second)[0]).begins_with("--"), "with a line between them")
	first.free()
	second.free()
	r.free()
