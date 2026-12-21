## Drink kinds and how they read on screen. Same vocabulary as Slay the Spirits.
extends RefCounted

const SIP := "sip"
const SHOT := "shot"
const CHUG := "chug"
const FINISH := "finish"
const WATER := "water"

const KINDS := [SIP, SHOT, CHUG, FINISH, WATER]

## Kinds that scale with a count. A chug or a finished drink is a chug no matter what.
const COUNTED := [SIP, SHOT, WATER]


static func is_valid(kind: String) -> bool:
	return kind in KINDS


## "1 SIP", "3 SIPS", "SHOT", "2 SHOTS", "CHUG", "FINISH YOUR DRINK", "SIP OF WATER".
static func label(kind: String, count: int) -> String:
	match kind:
		SIP:
			return "%d SIP%s" % [count, "" if count == 1 else "S"]
		SHOT:
			return "SHOT" if count == 1 else "%d SHOTS" % count
		CHUG:
			return "CHUG"
		FINISH:
			return "FINISH YOUR DRINK"
		WATER:
			return "SIP OF WATER" if count == 1 else "%d SIPS OF WATER" % count
	return "%d %s" % [count, kind.to_upper()]
