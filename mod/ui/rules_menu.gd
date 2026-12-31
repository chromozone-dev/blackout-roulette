## F1: the gamemode and the mutations (catalog.gd) and whatever each has to set, as one more screen of the game's lobby.
##
## Outside a match it edits your own settings: what applies when you host. Every change is saved
## straight away (settings.gd) and takes effect from the next match you host. In a match it shows
## what's in play, read-only: the host's, as each mutation shares it.
##
## A mutation with something to set has a page (Mutation.menu_page()), an object with:
##   fill(menu)       adds its widgets to menu.left (under the mutations) and menu.right
##   title(menu)      what a match is called with it on
##   can_reset(menu), reset(menu)   whether the host changed anything, and undoing it
extends "terminal.gd"

const Catalog = preload("../catalog.gd")
const MatchSettings = preload("../sdk/match_settings.gd")

const LEFT := Rect2(130, 34, 350, 450)
const RIGHT := Rect2(500, 34, 350, 380)
const HELP := Rect2(500, 418, 350, 70)
const ACTIONS_Y := 494.0
const IDLE_HELP := "Point at anything to see what it does."

var version := ""   # shown on top, so friends can compare
var mode := ""      # the gamemode chosen, or being played
var players := 0    # in the lobby
var settings        # settings.gd while editing
var shared := {}    # the view: mutation id -> what the host shared
var mutations: Array = [] # ids: switched on, or in play
var page_number := 0 # of the right side, if its owner has more than fits
var pages := 1

var title: Label
var mutes: VBoxContainer # the gamemodes and the mutations
var left: VBoxContainer  # under them: a mutation's page
var right: VBoxContainer
var return_button: Button
var _sub: Label
var _reset: Button


func _ready() -> void:
	super()
	var side := column(page, LEFT)
	title = text("", SIZE_TITLE)
	title.custom_minimum_size.y = 30
	side.add_child(title)
	_sub = text("", SIZE_SMALL)
	side.add_child(_sub)
	side.add_child(gap())
	mutes = column(side)
	side.add_child(gap())
	left = column(side)
	right = column(page, RIGHT)
	help_line(HELP)
	_reset = action("REVERT TO PRESET", func():
		for p in _menu_pages():
			p.reset(self)
		save())
	_reset.position = Vector2(RIGHT.position.x, ACTIONS_Y)
	page.add_child(_reset)
	return_button = action("RETURN [F1]", close)
	return_button.position = Vector2(LEFT.position.x, ACTIONS_Y)
	page.add_child(return_button)


## Your own settings, editable. `lobby`: see terminal.gd.
func open_editor(your_settings, lobby: Node = null) -> void:
	if is_open():
		return
	editable = true
	settings = your_settings
	shared = {}
	_open(lobby)


## The match in progress, read-only.
func open_view(session) -> void:
	var said := {}
	for m in session.playing():
		said[m.id] = m.share()
	show_match(session.mode.INFO.id, said)


## `what`: {mutation in play: what it shares}.
func show_match(in_mode: String, what: Dictionary) -> void:
	if is_open():
		return
	editable = false
	settings = null
	mode = in_mode
	shared = what
	_open(null)


func _open(lobby: Node) -> void:
	page_number = 0
	say(IDLE_HELP)
	refresh()
	open_over(lobby)


## After any change: keep it and show it.
func save() -> void:
	settings.save()
	refresh()


func refresh() -> void:
	if editable:
		mode = settings.mode
	point(false) # the button under the pointer is about to go
	for box in [mutes, left, right]:
		for c in box.get_children():
			c.queue_free()
	var here := Catalog.MUTATIONS.keys().filter(func(id): return Catalog.supports(id, mode))
	mutations = here.filter(func(id): return settings.has_mutation(id) if editable else shared.has(id))
	pages = 1

	mutes.add_child(section("GAMEMODE"))
	var played: Dictionary = Catalog.MODES[mode].INFO
	mutes.add_child(pick_row(played.title, "<>", played.about, step_mode) if editable else text(played.title, SIZE_ROW))
	mutes.add_child(gap())
	mutes.add_child(section("MUTATIONS"))
	if here.is_empty():
		mutes.add_child(text("(NONE FOR THIS GAMEMODE YET)", SIZE_SMALL))
	for id in here:
		var info := Catalog.info(id)
		mutes.add_child(check_row(info.title, id in mutations, info.about, toggle_mutation.bind(id)))
	if editable and _recommended() != "":
		mutes.add_child(_recommended_row())
		mutes.add_child(text("(%s)" % (_recommended() if settings.recommended_settings else "WHAT YOU SET YOURSELF"), SIZE_SMALL))
	for id in here:
		if not id in mutations and Catalog.info(id).has("off"):
			mutes.add_child(gap())
			mutes.add_child(text("(%s)" % Catalog.info(id).off, SIZE_SMALL))

	title.text = "BLACKOUT ROULETTE" + (" V" + version if version != "" else "") if editable else "THIS MATCH"
	_sub.text = "(YOUR RULES WHEN YOU HOST, FROM THE NEXT MATCH)" if editable else "(THE HOST'S RULES)"
	_reset.visible = false
	for p in _menu_pages():
		p.fill(self)
		if editable:
			_reset.visible = _reset.visible or p.can_reset(self)
		else:
			title.text = "THIS MATCH: " + p.title(self)


func _menu_pages() -> Array:
	return mutations.map(func(id): return Catalog.MUTATIONS[id].menu_page()).filter(func(p): return p != null)


func step_mode(step: int) -> void:
	settings.mode = step_of(Catalog.MODES.keys(), mode, step)
	page_number = 0
	save()
	say(Catalog.MODES[mode].INFO.about)


func toggle_mutation(id: String) -> void:
	if editable:
		settings.toggle_mutation(id)
		save()


## The match settings that suit the gamemode and the mutations that are on ("" if none asks for any).
func _recommended() -> String:
	return MatchSettings.words(MatchSettings.together(Catalog.needs(mode, mutations, players if players > 1 else 4)))


## Set the match up the way that suits them, or leave it to the host (lobby_settings.gd).
func _recommended_row() -> Control:
	var on: bool = settings.recommended_settings
	var help := "Puts these into CUSTOMIZE MATCH SETTINGS. Change them there afterwards and yours count, until you pick another gamemode or mutation."
	return check_row("RECOMMENDED MATCH SETTINGS", on, help, func():
		settings.recommended_settings = not on
		save())


# --- For the mutations' pages ----------------------------------------------------------------------------

## The heading of the right side, with buttons if it takes more than one page. Then add every row,
## with row.visible = on_page(index, per_page).
func pager(heading: String, rows: int, per_page: int) -> Control:
	pages = maxi(1, ceili(rows / float(per_page)))
	page_number = clampi(page_number, 0, pages - 1)
	var line := row("")
	if pages > 1:
		line.add_child(button("<", turn_page.bind(-1)))
		line.add_child(button(">", turn_page.bind(1)))
	line.add_child(text(heading + (": PAGE %d/%d" % [page_number + 1, pages] if pages > 1 else ""), SIZE_HEAD))
	line.custom_minimum_size.y = ROW_HEIGHT + 6
	return line


func on_page(index: int, per_page: int) -> bool:
	return index / per_page == page_number


func turn_page(step: int) -> void:
	var to := clampi(page_number + step, 0, pages - 1)
	if to != page_number:
		page_number = to
		refresh()


func on_wheel(step: int) -> void:
	turn_page(step)


## The option `step` places on from the current one, round and round.
static func step_of(options: Array, current, step: int):
	return options[posmod(options.find(current) + step, options.size())]
