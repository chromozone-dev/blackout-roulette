## How the hooks reach the match being played. Hooks stay as small as they can: they say what
## happened and apply the answer. They replace the game's scripts for good, so they must do nothing
## when there's no match of ours (every one of these can be null).
extends RefCounted

const GunMode = preload("../gun/gun_mode.gd")


static func session(hook: Node):
	var mod = hook.get_node_or_null("/root/BlackoutRoulette")
	return mod.session if mod != null and is_instance_valid(mod.session) else null


static func mode(hook: Node):
	var s = session(hook)
	return s.mode if s != null else null


## The gamemode, if it's one with the gun.
static func gun(hook: Node):
	var m = mode(hook)
	return m if m is GunMode else null
