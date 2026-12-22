## Tracks one shotgun load from the players' point of view: what's left, the odds a player
## would work out from what's public, and what each player knows privately.
##
## Counts are kept by each shell's *original* type (as announced at load). An inverter flips
## the shell in the chamber, so when that shell comes out we flip what we saw back before
## taking it off the count. That keeps the public odds right even after inverters.
extends RefCounted

## Whether shooting yourself at exactly even odds is a bold move. Not here: it's common enough.
const EVEN_IS_BRAVE := false

const LIVE := "live"
const BLANK := "blank"

var lives := 0
var blanks := 0
## Shells that have left the gun this load (shot or ejected by beer).
var spent := 0
## Inverters used on the shell currently in the chamber.
var chamber_flips := 0
## Sockets that used an inverter on the shell in the chamber.
var inverted_by: Array[int] = []
## socket -> what that player knows the chambered shell is right now.
var known := {}
## socket -> {absolute shell index: type} from burner phones, for shells not chambered yet.
var phone := {}


func load_shells(live_count: int, blank_count: int) -> void:
	lives = live_count
	blanks = blank_count
	spent = 0
	phone = {}
	_reset_chamber()


## An event (gun_adapter.gd) is about to be judged. For stand-ins that need to know which shell it's about.
func look_at(_event: Dictionary) -> void:
	pass


func remaining() -> int:
	return lives + blanks


## The chance the chambered shell is live, as `socket` can work it out. 1.0 or 0.0 when they
## know. With nothing left (shouldn't happen) it's 0.
func p_live(socket: int) -> float:
	if known.has(socket):
		return 1.0 if known[socket] == LIVE else 0.0
	if remaining() <= 0:
		return 0.0
	var p := float(lives) / float(remaining())
	return 1.0 - p if chamber_flips % 2 == 1 else p


## Did `socket` check this shell with an item (magnifying glass, burner phone)? Certainty from
## counting alone doesn't count as checking: that's just odds of 0 or 1.
func is_informed(socket: int) -> bool:
	return known.has(socket)


## Who learned this shell from a burner phone (before it came up), excluding nobody.
func phone_revealers() -> Array[int]:
	var out: Array[int] = []
	for s in phone:
		if (phone[s] as Dictionary).has(spent):
			out.append(s)
	return out


func magnify(socket: int, chamber_type: String) -> void:
	known[socket] = chamber_type


## `verbal_index` is the burner phone's 1-based position counted from the chamber (chamber = 1),
## `shell` what it said. -1 / "" means the phone had nothing to say (two shells or fewer).
func phone_call(socket: int, verbal_index: int, shell: String) -> void:
	if verbal_index < 1 or shell == "":
		return
	if not phone.has(socket):
		phone[socket] = {}
	phone[socket][spent + verbal_index - 1] = shell


## Anyone who knew the chambered shell now knows the opposite. The person inverting learns
## nothing new unless they already knew.
func invert(socket: int) -> void:
	chamber_flips += 1
	if not inverted_by.has(socket):
		inverted_by.append(socket)
	for s in known:
		known[s] = _flip(known[s])


## The chambered shell leaves the gun and everyone sees it. `seen` is what it actually was.
func advance(seen: String) -> void:
	var original := _flip(seen) if chamber_flips % 2 == 1 else seen
	if original == LIVE:
		lives = maxi(lives - 1, 0)
	else:
		blanks = maxi(blanks - 1, 0)
	spent += 1
	_reset_chamber()
	for s in phone:
		var calls: Dictionary = phone[s]
		if calls.has(spent):
			known[s] = calls[spent]


func _reset_chamber() -> void:
	chamber_flips = 0
	inverted_by = []
	known = {}


static func _flip(t: String) -> String:
	return BLANK if t == LIVE else LIVE
