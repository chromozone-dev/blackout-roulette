## Gives an animator animations of its own. The game shares one library between every player, so
## changing it would change everyone.
extends RefCounted


## `edit(name, animation)` returns what to use in an animation's place: itself, or a changed copy.
## Whoever calls this runs what's added to `undo` to put the game's back. Null if there's none.
static func give(player: AnimationPlayer, undo: Array, edit := Callable()) -> AnimationLibrary:
	var shared := player.get_animation_library("")
	if shared == null:
		return null
	var own := AnimationLibrary.new()
	for name in shared.get_animation_list():
		var a: Animation = shared.get_animation(name)
		own.add_animation(name, edit.call(name, a) if edit.is_valid() else a)
	player.remove_animation_library("")
	player.add_animation_library("", own)
	undo.append(func():
		if is_instance_valid(player):
			player.remove_animation_library("")
			player.add_animation_library("", shared))
	return own


## Swaps one animation, in a library this player alone has. An animator holds on to the last animation
## it played, even once it's over: taking that out from under it crashes the game at the next play()
## (Godot 4.1), so it has to let go first.
static func replace(player: AnimationPlayer, name: String, a: Animation) -> void:
	var own := player.get_animation_library("")
	if own.get_animation(name) == a:
		return
	player.stop(true)
	own.remove_animation(name)
	own.add_animation(name, a)
