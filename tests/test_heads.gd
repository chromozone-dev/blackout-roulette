extends "res://tests/test_case.gd"
## Who looks where (sdk/heads.gd): the angles, the packets, and who believes whom.

const Heads = preload("res://mod/sdk/heads.gd")
const Network = preload("res://tests/test_network.gd")
const Dice = preload("res://tests/test_dice_match.gd")


## Steam between two machines, on our channel.
class Wire:
	extends RefCounted
	var me := 0
	var box := []      # what's come in
	var others := {}   # steam id -> Wire
	var puts := 0
	func put(to: int, data: PackedByteArray) -> void:
		puts += 1
		if others.has(to):
			others[to].box.append([me, data])
	func take() -> Array:
		var out := box
		box = []
		return out


class Gaze:
	extends "res://mod/sdk/heads.gd"
	var look := Vector2.ZERO
	func mine() -> Vector2: return look


func test_which_way_they_look() -> void:
	eq(Heads.direction(Heads.HEAD + Vector3(-5, 0, 0)), Vector2.ZERO, "straight across the table")
	near(Heads.direction(Heads.HEAD + Vector3(-5, 0, 5)).x, 45.0, "their left", 0.001)
	near(Heads.direction(Heads.HEAD + Vector3(-5, 0, -5)).x, -45.0, "their right", 0.001)
	near(Heads.direction(Heads.HEAD + Vector3(-5, -5, 0)).y, -45.0, "down", 0.001)


func test_heads_turn_the_same_way() -> void:
	for look in [Vector2(30, 0), Vector2(-60, 20), Vector2(0, -40), Vector2(80, -30)]:
		var to: Vector3 = Heads.turned_by(look) * Vector3(0, 0, 1) # it faces +Z, its left is +X
		near(rad_to_deg(atan2(to.x, to.z)), look.x, "yaw of %s" % look, 0.01)
		near(rad_to_deg(asin(to.y)), look.y, "pitch of %s" % look, 0.01)


func test_the_camera_is_not_the_head() -> void:
	var eye := Vector3(14.19, 8.56, 0)
	var on_table := Heads.seen_from(eye, Vector3(-1, -1, 0).normalized())
	near(on_table.y, Heads.TABLE_TOP, "it looks at the table", 0.001)
	near(on_table.x, 14.19 - 8.07, "there", 0.001)
	ok(Heads.direction(on_table).y > -45.0, "and the head, lower down, needn't bend as far")
	near(Heads.seen_from(eye, Vector3.LEFT).x, 14.19 - Heads.FAR, "level: at something far off", 0.001)


func test_packets() -> void:
	var looks := {0: Vector2(105, -55), 1: Vector2(-105, 45), 3: Vector2(0, -12)}
	eq(Heads.unpack(Heads.pack(looks)), looks)
	eq(Heads.pack(looks).size(), 10, "small")
	eq(Heads.unpack(Heads.pack({2: Vector2(127, -127)})), {2: Vector2(105, -55)}, "no owls")
	for bad in [[], [1], [1, 0], [2, 0, 0, 0], [1, 0, 0, 0, 0], range(200)]:
		eq(Heads.unpack(PackedByteArray(bad)), {}, "%s" % [bad.size()])


func test_everyone_hears_where_you_look() -> void:
	var seats := looking()
	var h = seats[0]
	var c = seats[1]
	var ack := Network.new()
	c.heads.look = Vector2(40.4, -10)
	c.heads.say()
	eq(c.heads.wire.puts, 0, "not before the host says it has the same mod")
	h.heads.say()
	eq(h.heads.wire.puts, 0, "nor the other way around")
	ack.ack(c)
	c.heads.say()
	h.heads.hear()
	eq(h.heads._looks[1], Vector2(40, -10), "the host knows")
	h.heads._looks[2] = Vector2(-70, 5) # the third one, over there
	h.heads.look = Vector2(-20, 0)
	h.heads.say()
	c.heads.hear()
	eq(c.heads._looks, {0: Vector2(-20, 0), 1: Vector2(40.4, -10), 2: Vector2(-70, 5)}, "and everyone's told, but keeps their own")
	var said: int = h.heads.wire.puts
	h.heads.say()
	eq(h.heads.wire.puts, said, "nothing new: nothing sent")
	h.heads._since_changed = Heads.ANYWAY
	h.heads.say()
	eq(h.heads.wire.puts, said + 1, "until it's time to say it again")
	Network.new().done(seats)


func test_nobody_turns_someone_elses_head() -> void:
	var seats := looking()
	var h = seats[0]
	var c = seats[1]
	Network.new().ack(c)
	h.heads.wire.box = [
		[Network.CLIENT, Heads.pack({0: Vector2(9, 9)})],                     # says it's the host's: it's still theirs
		[Network.CLIENT, Heads.pack({1: Vector2(1, 1), 2: Vector2(9, 9)})],   # two at once
		[77, Heads.pack({2: Vector2(9, 9)})],                                 # a stranger
		[Dice.THIRD, Heads.pack({2: Vector2(9, 9)})],                         # at the table, but who knows what they run
	]
	h.heads.hear()
	eq(h.heads._looks, {1: Vector2(9, 9)})
	c.heads.wire.box = [[Dice.THIRD, Heads.pack({2: Vector2(9, 9)})], [Network.HOST, PackedByteArray([1, 2])]]
	c.heads.hear()
	eq(c.heads._looks, {}, "a player only listens to the host")
	var other_build := looking()
	Network.new().ack(other_build[1], "0.1 (x)")
	other_build[0].heads.say()
	eq(other_build[0].heads.wire.puts, 0, "another build doesn't read these")
	Network.new().done(other_build)
	Network.new().done(seats)


func looking() -> Array:
	var seats: Array = Dice.new().match_of()
	for s in seats:
		s.heads.free()
		s.heads = Gaze.new()
		s.heads.session = s
		s.add_child(s.heads)
		s.heads.wire = Wire.new()
		s.heads.wire.me = Network.HOST if s.is_host() else Network.CLIENT
	seats[0].heads.wire.others[Network.CLIENT] = seats[1].heads.wire
	seats[1].heads.wire.others[Network.HOST] = seats[0].heads.wire
	return seats
