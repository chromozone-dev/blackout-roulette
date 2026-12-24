## Last Call: the drinking game. The host's referee calls who drinks, everyone sees the card and
## keeps the tab. This is the part that's the same whatever is being played; each gamemode's adapter
## brings its referee and feeds it.
extends "../../sdk/mutation.gd"

const INFO := {
	"id": "last_call", "title": "LAST CALL", "default": true, "everyone": false,
	"about": "The drinking game: the table calls who drinks and keeps the tab. Where there's a briefcase, it brings new drinks.",
	"off": "LAST CALL IS OFF: NO DRINK CALLS, NO NEW ITEMS",
}
const ADAPTERS := {
	"buckshot": preload("buckshot/adapter.gd"),
	"russian_roulette": preload("russian_roulette/adapter.gd"),
	"liars_dice": preload("liars_dice/adapter.gd"),
	"liars_deck": preload("liars_deck/adapter.gd"),
}
const OPTIONS := preload("options.gd")

const Tab = preload("tab.gd")
const TabView = preload("tab_view.gd")
const Receipt = preload("receipt.gd")
const Drinks = preload("drinks.gd")
const RulesPage = preload("rules_page.gd")
const Items = preload("bar/items.gd")
const DrinkItem = preload("bar/drink_item.gd")

var tab := Tab.new()
var referee              # host: referee.gd
var _view: TabView
var _receipt: Receipt
## The rules in play: ours as host, the host's as client.
var _rules := {}
var _dials := {}
var _label := ""


static func menu_page():
	return RulesPage.new()


static func new_items() -> Array:
	return Items.specs(DrinkItem)


func prepare() -> void:
	_view = TabView.new()
	_view.last_call = self
	session.add_child(_view)
	_receipt = Receipt.new(session)
	session.add_child(_receipt)
	await adapter.prepare()


func retire() -> void:
	for n in [_view, _receipt]:
		if is_instance_valid(n):
			n.queue_free()


func report() -> Dictionary:
	return adapter.report()


func on_roster() -> void:
	adapter.on_roster()


func begin() -> void:
	var options = session.settings.options.last_call
	var mode_id: String = session.mode.INFO.id
	_rules = options.rules(mode_id)
	_dials = options.dials[mode_id].duplicate()
	_label = options.label(mode_id)
	referee = adapter.make_referee(_rules, _dials)
	referee.set_players(session.table.sockets())
	session.log_line("refereeing %d players with %s rules" % [session.table.sockets().size(), _label])


func share() -> Dictionary:
	return {"label": _label, "rules": _rules, "dials": _dials, "items": adapter.share_items()}


func take(shared: Dictionary) -> void:
	_label = String(shared.get("label", ""))
	_rules = shared.get("rules", {}) if shared.get("rules", {}) is Dictionary else {}
	_dials = shared.get("dials", {}) if shared.get("dials", {}) is Dictionary else {}
	adapter.take_items(shared.get("items", {}) if shared.get("items", {}) is Dictionary else {})


## The drink rules in play (rulebook.gd).
func rules() -> Dictionary:
	return _rules


func banner() -> Dictionary:
	return {"tag": "%s RULES" % _label.to_upper(), "lines": adapter.banner() + ["HOLD TAB FOR THE TAB · F1 FOR THE RULES"]}


func note() -> String:
	return adapter.note()


## Host: something happened that may cost a drink. `delay`: seconds until its card, so it lands with
## the animation.
func judge(event: Dictionary, delay: float) -> void:
	if referee == null or not session.is_host():
		return
	referee.set_players(session.table.sockets())
	var calls: Array[Dictionary] = referee.handle(event)
	session.log_line("event %s -> %s" % [JSON.stringify(event), str(calls.map(func(c): return c.rule))])
	for call in calls:
		call["delay"] = delay
		session.send(id, "call", {"call": call})
		_apply(call)


func receive(alias: String, payload: Dictionary) -> void:
	if alias == "call" and payload.get("call", {}) is Dictionary:
		_apply(payload.call)


func on_match_end() -> void:
	var lines: Array[String] = []
	for s in tab.ranking(session.table.sockets()):
		lines.append("%s: %s" % [session.table.name_of(s), tab.summary(s) if tab.summary(s) != "" else "clean"])
	session.log_line("the tab: " + "; ".join(lines))
	session.later(8.5, _view.pin.bind(16.0))


func _apply(call: Dictionary) -> void:
	if call.is_empty():
		return
	tab.add_call(call)
	var names = session.table
	var who: Array = call.get("drinks", []).map(func(d): return "%s %s %d" % [names.name_of(int(d.socket)), d.kind, int(d.count)])
	session.log_line("CALL %s (%s): %s" % [call.rule, String(call.get("detail", "")).replace("{subject}", names.name_of(int(call.get("subject", -1)))), ", ".join(who)])
	if _receipt != null: # nothing to print on before prepare()
		session.later(float(call.get("delay", 0.0)), _receipt.print_call.bind(_printed(call)))


## A call as it's printed (receipt.gd).
func _printed(call: Dictionary) -> Dictionary:
	var subject := int(call.get("subject", -1))
	var me: int = session.table.local_socket()
	var name := func(socket: int) -> String: return String(session.table.name_of(socket)).to_upper()
	var lines: Array = call.get("drinks", []).map(func(d):
		var you := int(d.socket) == me
		return ["YOU" if you else name.call(int(d.socket)), Drinks.label(d.kind, int(d.count)), you])
	var handout: Dictionary = call.get("handout", {})
	if not handout.is_empty():
		var you := subject == me
		lines.append(["YOU HAND OUT" if you else name.call(subject) + " HANDS OUT", Drinks.label(handout.kind, int(handout.count)), you])
	return {"id": call.rule, "title": call.title, "detail": String(call.get("detail", "")).replace("{subject}", name.call(subject)), "entries": lines}
