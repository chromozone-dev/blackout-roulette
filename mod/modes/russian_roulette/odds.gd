## The odds in a cylinder. With so few live rounds in it, hearing about one chamber says something
## about all the others: told the fourth one is live, you know you're safe until then.
extends "../../sdk/gun/shell_tracker.gd"

const Items = preload("items/catalog.gd")
const CHAMBERS := 6

## Live rounds slipped in behind the chamber in line. They don't count until it's been pulled.
var slipped := 0


func load_shells(live_count: int, blank_count: int) -> void:
	super(live_count, blank_count)
	slipped = 0


## The revolver's own items change what's in it, and everyone sees them used. What the mirror shows is only
## for whoever looks in it: the same as checking it with the magnifying glass.
func look_at(event: Dictionary) -> void:
	if event.get("type", "") == "item":
		match int(event.item):
			Items.GUN_OIL:
				_spin_again()
			Items.LOOSE_ROUND:
				_slip_in()
			Items.DENTISTS_MIRROR:
				if event.get("chamber", "") in [LIVE, BLANK]:
					magnify(int(event.user), event.chamber)


func p_live(socket: int) -> float:
	var ahead := _heard_ahead(socket)
	# With a round slipped in, a live one further on may be that one: it says nothing about this chamber.
	if known.has(socket) or ahead.is_empty() or slipped > 0:
		return super(socket)
	var p := clampf(float(lives - ahead.count(LIVE)) / float(remaining() - ahead.size()), 0.0, 1.0)
	return 1.0 - p if chamber_flips % 2 == 1 else p


func advance(seen: String) -> void:
	super(seen)
	var fit := mini(slipped, blanks)
	lives += fit
	blanks -= fit
	slipped = 0


## Everything that was known is worth nothing now.
func _spin_again() -> void:
	var there := lives + slipped
	if chamber_flips % 2 == 1 and remaining() > 0: # an inverter took a live round out, or more likely made one
		there += roundi(1.0 - 2.0 * lives / remaining())
	load_shells(there, CHAMBERS - there)


## Where the phone found nothing there may be something now.
func _slip_in() -> void:
	slipped += 1
	for s in phone:
		for at in phone[s].keys():
			if phone[s][at] == BLANK:
				phone[s].erase(at)


## They also know this one if what they heard about the rest leaves nothing to guess.
func is_informed(socket: int) -> bool:
	if known.has(socket):
		return true
	return p_live(socket) in [0.0, 1.0] and lives > 0 and blanks > 0


## What their phone told them about the chambers after this one.
func _heard_ahead(socket: int) -> Array:
	var heard: Dictionary = phone.get(socket, {})
	return heard.keys().filter(func(at): return at > spent).map(func(at): return heard[at])
