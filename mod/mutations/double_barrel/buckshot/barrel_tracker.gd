## Double Barrel's stand-in for sdk/gun/shell_tracker.gd: the odds a player would work out, per barrel.
##
## One live and one blank go in, so there are only two ways the gun can be loaded. A player rules
## one out by checking a barrel; once a shell has left the gun, everybody has. An inverter changes
## what comes out of a barrel, not which way it was loaded, so each barrel counts its flips.
##
## Aim it at the barrel an event is about (look_at() does), then use it like the ordinary tracker.
extends RefCounted

## Two shells never make a live more likely than not, so here an even bet is a brave one.
const EVEN_IS_BRAVE := true

const LIVE := "live"
const BLANK := "blank"
const LEFT := 0
const RIGHT := 1
const BOTH := 2

## Who inverted the shell(s) in the aimed barrel(s).
var inverted_by: Array[int]:
	get:
		var out: Array[int] = []
		for b in _aimed_barrels():
			for s in _inverters[b]:
				if not out.has(s):
					out.append(s)
		return out

var _aim := LEFT
var _loaded := [false, false]
var _flips := [0, 0]
var _inverters := [[], []]
## The barrel that was loaded with the live, once everyone knows it (-1: not yet).
var _public := -1
## socket -> the barrel they know was loaded with the live, because they checked.
var _checked := {}


func load_shells(_live_count: int = 1, _blank_count: int = 1) -> void:
	_loaded = [true, true]
	_flips = [0, 0]
	_inverters = [[], []]
	_public = -1
	_checked = {}
	_aim = LEFT


func aim(barrel: int) -> void:
	_aim = clampi(barrel, LEFT, BOTH)


func look_at(event: Dictionary) -> void:
	if int(event.get("barrel", -1)) >= 0:
		aim(int(event.barrel))


func remaining() -> int:
	return _loaded.count(true)


## The chance the aimed barrel fires a live, as `socket` can work it out. For both barrels: the
## chance that at least one does.
func p_live(socket: int) -> float:
	var ways := [LEFT, RIGHT]
	if _public >= 0:
		ways = [_public]
	elif _checked.has(socket):
		ways = [_checked[socket]]
	var hits := 0
	for live_in in ways:
		if _aimed_barrels().any(func(b): return _type_if(b, live_in) == LIVE):
			hits += 1
	return float(hits) / ways.size()


## Did `socket` check with an item? Knowing from what's already been fired doesn't count. Firing both
## barrels does: there's no bet in a sure thing.
func is_informed(socket: int) -> bool:
	return _aim == BOTH or _checked.has(socket)


## No burner phone in this mode.
func phone_revealers() -> Array[int]:
	return []


func phone_call(_socket: int, _index: int, _shell: String) -> void:
	pass


func magnify(socket: int, seen: String) -> void:
	_checked[socket] = _live_barrel(_aim, seen)


func invert(socket: int) -> void:
	_flips[_aim] += 1
	if not socket in _inverters[_aim]:
		_inverters[_aim].append(socket)


## The aimed barrel's shell leaves the gun and everyone sees it.
func advance(seen: String) -> void:
	if _aim == BOTH:
		_loaded = [false, false]
		return
	_public = _live_barrel(_aim, seen)
	_loaded[_aim] = false


func _aimed_barrels() -> Array:
	return [LEFT, RIGHT] if _aim == BOTH else [_aim]


## What `barrel` fires if the live went into `live_in`.
func _type_if(barrel: int, live_in: int) -> String:
	var live := barrel == live_in
	return LIVE if live != (_flips[barrel] % 2 == 1) else BLANK


## Which barrel got the live, given what `barrel` turned out to hold.
func _live_barrel(barrel: int, seen: String) -> int:
	return barrel if _type_if(barrel, barrel) == seen else 1 - barrel
