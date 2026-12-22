## Who at the table has the mod. Some things work with any mix of players; others don't: a player
## without the mod has no model or animation for a new item and their game would break when one is
## used. So in "auto" (the default) those are only on once every player in the lobby has told the host
## they run the same build. Until then, and whenever in doubt, they stay off.
extends RefCounted

const AUTO := "auto"
const ON := "on"   ## the host's call: everyone swears they have the mod
const OFF := "off"
const MODES := [AUTO, ON, OFF]


## members: steam ids in the lobby (the host included). acks: {steam id: mod build} from the
## players who said hello; a build is the version plus a fingerprint of the mod's files, so two
## different builds never pass as the same one. Returns {everyone, missing: [ids], mismatched: [ids], reason}.
static func decide(mode: String, version: String, host_id: int, members: Array, acks: Dictionary, bots: bool = false) -> Dictionary:
	var out := {"everyone": false, "missing": [], "mismatched": [], "reason": ""}
	if mode == OFF:
		out.reason = "off in settings"
		return out
	if bots:
		out.everyone = true
		out.reason = "bot match"
		return out
	for id in members:
		if int(id) == host_id:
			continue
		if not acks.has(int(id)):
			out.missing.append(int(id))
		elif String(acks[int(id)]) != version:
			out.mismatched.append(int(id))
	if mode == ON:
		out.everyone = true
		out.reason = "forced on in settings"
		return out
	out.everyone = out.missing.is_empty() and out.mismatched.is_empty()
	if out.everyone:
		out.reason = "everyone has Blackout Roulette " + version
	elif not out.mismatched.is_empty():
		out.reason = "someone has a different Blackout Roulette version"
	else:
		out.reason = "not everyone has Blackout Roulette"
	return out


## What the host has that every modded player has too: theirs is {steam id: [keys]}.
static func shared(keys: Array, theirs: Dictionary) -> Array:
	return keys.filter(func(k): return theirs.values().all(func(t): return k in t))
