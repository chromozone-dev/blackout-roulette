## Liar's Deck's cards (modes/liars_deck): what's in the deck, which way they face, and that they can be read.
extends "test_case.gd"

const Cards = preload("res://mod/modes/liars_deck/rules/cards.gd")
const Card = preload("res://mod/modes/liars_deck/table/card.gd")
const Fan = preload("res://mod/modes/liars_deck/table/fan.gd")
const Deck = preload("res://mod/modes/liars_deck/table/deck.gd")
const Tally = preload("res://mod/modes/liars_deck/table/tally.gd")
const Guns = preload("res://mod/modes/liars_deck/rules/guns.gd")
const Felt = preload("res://mod/modes/liars_deck/table/felt.gd")

## Where the letter in a card's top left corner is.
const LETTER := [Vector2(-0.5, 0.72), Vector2(-0.32, 0.72), Vector2(-0.5, 0.5), Vector2(-0.32, 0.5)]


func _fan() -> Fan:
	var fan := Fan.new()
	ok(fan.build(ProjectSettings.globalize_path("res://mod")), "the model loads")
	return fan


func test_the_deck() -> void:
	var deck := Cards.deck()
	eq(deck.size(), 4 * Cards.EACH + 2, "four hands, and two that nobody sees")
	for rank in Cards.RANKS:
		eq(deck.count(rank), 6, Cards.title(rank))
		eq(Cards.matching(deck, rank), 8, "with the jokers")
	ok(not Cards.JOKER in Cards.RANKS, "no hand is about jokers")
	ok(not Cards.RANKS.any(func(r): return Cards.counts(Cards.UNKNOWN, r)), "a card nobody knows counts for nothing")
	eq([Cards.title(Cards.ACE), Cards.title(Cards.KING, 2)], ["ACE", "KINGS"])


func test_a_card_nobody_knows_gives_nothing_away() -> void:
	var fan := _fan()
	var c: Card = fan.new_card(Cards.UNKNOWN)
	eq(c._mesh.mesh, fan._meshes["blank"])
	for v in Cards.RANKS + [Cards.JOKER]:
		c.show_value(v)
		ok(c._mesh.mesh != fan._meshes["blank"], Cards.title(v))
	fan.free()


func test_the_model_is_as_big_as_we_think() -> void:
	var fan := _fan()
	for name in Cards.NAMES.values():
		var box: AABB = fan._meshes[name].get_aabb()
		near(box.size.x, Card.WIDTH, name, 0.01)
		near(box.size.y, Card.HEIGHT, name, 0.01)
		near(box.size.z, Card.BEND + Card.THICK, name, 0.01)
	fan.free()


func test_which_way_they_face() -> void:
	near(Card.lying(Vector3.ZERO, true).basis.z.y, 1.0, "face up")
	near(Card.lying(Vector3.ZERO, false).basis.z.y, -1.0, "face down")
	for i in 5:
		ok(Fan.at_rest(i, 5).basis.z.y < -0.99, "a hand on the table is face down")
		ok(Fan.in_front(i, 5, i).basis.z.y < -0.99, "what's played is, too")
		var held := Fan.in_hand(i, 5, false)
		ok(held.basis.z.z > 0.7 and held.basis.y.y > 0.6, "held, it faces whoever holds it, the right way up")
		near(held.basis.determinant(), 1.0, "it's turned, not mirrored")


## Whichever are pushed up.
func test_every_corner_shows() -> void:
	for count in range(1, Cards.EACH + 1):
		for picked in 1 << count:
			var at := range(count).map(func(i): return Fan.in_hand(i, count, picked & (1 << i) != 0))
			for i in count:
				for spot in LETTER:
					var p: Vector3 = at[i] * Vector3(spot.x, spot.y, 0)
					var covered := range(i + 1, count).any(func(j):
						var q: Vector3 = at[j].affine_inverse() * p
						return absf(q.x) < Card.WIDTH / 2 and absf(q.y) < Card.HEIGHT / 2)
					ok(not covered, "card %d of %d, picked %d" % [i, count, picked])


## How far a card's middle line is from flat, there.
func _curve(x: float) -> float:
	return Card.BEND * (1.0 - pow(2.0 * x / Card.WIDTH, 2))


## None of `under` comes through `over`, looking at them from `over`'s own side `up` (+Z or -Z).
func _clear(over: Transform3D, under: Transform3D, bend: float) -> bool:
	for x in 9:
		for y in 9:
			var px := (x / 8.0 - 0.5) * Card.WIDTH
			var p: Vector3 = over * Vector3(px, (y / 8.0 - 0.5) * Card.HEIGHT, _curve(px) * bend)
			var q: Vector3 = under.affine_inverse() * p
			if absf(q.x) < Card.WIDTH / 2 and absf(q.y) < Card.HEIGHT / 2:
				var gap := q.z - _curve(q.x) * bend
				if (gap if bend == 1.0 else -gap) < Card.THICK * bend: # in the hand it's in front, on the table behind
					return false
	return true


func test_they_dont_pass_through_each_other() -> void:
	for i in range(1, Cards.EACH):
		for lower in i:
			ok(_clear(Fan.in_hand(i, 5, false), Fan.in_hand(lower, 5, false), 1.0), "held: %d over %d" % [i, lower])
			ok(_clear(Fan.in_hand(i, 5, false), Fan.in_hand(lower, 5, true), 1.0), "held: %d over %d, picked" % [i, lower])
			ok(_clear(Fan.at_rest(lower, 5), Fan.at_rest(i, 5), Card.FLAT), "lying: %d over %d" % [lower, i])
	for s in 200:
		for i in range(1, Cards.MOST):
			for lower in i:
				ok(_clear(Fan.in_front(i, 3, s), Fan.in_front(lower, 3, s), Card.FLAT), "played: %d over %d, seed %d" % [i, lower, s])


## Picked up, put down or played, a little too far included: none of them goes round the other way.
func test_they_turn_together() -> void:
	var palm := Transform3D(Basis(Vector3.RIGHT, Fan.LEAN), Fan.HELD)
	for step in 23:
		var t := step * 0.05
		var up := range(5).map(func(i): return Fan.at_rest(i, 5).interpolate_with(palm * Fan.in_hand(i, 5, false), t))
		var down := range(3).map(func(i): return (palm * Fan.in_hand(i + 1, 5, true)).interpolate_with(Fan.in_front(i, 3, 4), t))
		for cards in [up, down]:
			for i in range(1, cards.size()):
				ok(cards[i].basis.z.angle_to(cards[i - 1].basis.z) < 0.35, "card %d at %.2f" % [i, t])


func test_turned_over_its_the_right_way_up() -> void:
	for turn in [0.0, PI / 2, PI, -PI / 2]:
		var up := Fan.shown(0, 3, turn).basis * Basis(Vector3.RIGHT, -PI)
		var to_them := Basis(Vector3.UP, turn) * Vector3.BACK
		near((up * Vector3.UP).dot(to_them), -1.0, "its top's away from whoever sits there", 0.01)
		ok((Fan.shown(2, 3, turn).origin - Fan.shown(0, 3, turn).origin).normalized().dot(to_them.cross(Vector3.DOWN)) > 0.99, "and it's read from left to right")
	var over := Card.lying(Vector3.ZERO, false).basis * Basis(Vector3.RIGHT, -PI)
	ok(over.is_equal_approx(Card.lying(Vector3.ZERO, true).basis), "for whoever played it")


func test_what_they_played_and_what_they_hold_dont_touch() -> void:
	for i in Cards.EACH:
		ok(Fan.at_rest(i, 5).origin.z - Card.HEIGHT / 2 > Card.HEIGHT / 2, "their hand's nearer to them")


## Turned over, for whoever sits anywhere around the table, and the ones that gave them away are bigger by then.
func test_whats_turned_over_has_the_table_to_itself() -> void:
	var pile := []
	for left in [0, 2, 12]: # with four players, and with two
		for i in 22 - left:
			pile.append(Deck.tossed(i, left))
	for turn in [0.0, PI / 2, PI, -PI / 2]:
		for count in range(1, Cards.MOST + 1):
			for i in count:
				var card := Fan.shown(i, count, turn)
				card.basis = card.basis.scaled(Vector3.ONE * Card.GROWN)
				for x in [-0.5, 0.5]:
					for y in [-0.5, 0.5]:
						var corner := card * Vector3(x * Card.WIDTH, y * Card.HEIGHT, 0) + Vector3(0, 0, Felt.PLACE.x) # from the middle
						ok(Vector2(corner.x, corner.z).length() > 1.55, "it's off the pile")
				if i > 0:
					ok(card.origin.distance_to(Fan.shown(i - 1, count, turn).origin) > Card.WIDTH * Card.GROWN + 0.03, "and next to the one before")
	for t in pile:
		for x in [-0.5, 0.5]:
			for y in [-0.5, 0.5]:
				var corner: Vector3 = t * Vector3(x * Card.WIDTH, y * Card.HEIGHT, 0)
				ok(Vector2(corner.x, corner.z).length() < 1.55, "the pile's a pile")


func test_the_pile_doesnt_pass_through_itself() -> void:
	for i in range(1, 20):
		for lower in range(maxi(0, i - 3), i):
			ok(_clear(Deck.tossed(i, 2), Deck.tossed(lower, 2), Card.FLAT), "%d over %d" % [i, lower])


func test_out_of_play_theyre_gone_from_the_hand() -> void:
	var fan := _fan()
	tree().root.add_child(fan)
	var deck := Deck.new()
	tree().root.add_child(deck)
	deck.build(fan)
	deck.leave(2)
	for v in [Cards.ACE, Cards.KING, Cards.QUEEN]:
		fan.hand.append(fan.new_card(v))
	fan.held = true
	var last: Card = fan.hand[2]
	fan.play([0], 1)
	var out := fan.give_up_played()
	eq([out.size(), fan.played], [1, []])
	deck.take(out)
	fan.choose(0)
	out = fan.give_up_hand()
	eq(out[0], last, "the last one's the lowest")
	eq([fan.hand, fan.chosen, fan.held], [[], [], false])
	deck.take(out)
	eq([deck._tossed.size(), last.get_parent()], [3, deck])
	deck.leave(2)
	eq(deck._tossed, [], "and in the next hand it's one deck again")
	fan.free()
	deck.free()


func test_what_the_tally_says() -> void:
	eq(range(6).map(Guns.count), ["", "1/6", "2/6", "3/6", "4/6", "5/6"])
	eq(Tally.color_of(1), Color.WHITE)
	ok(Tally.color_of(5).is_equal_approx(Tally.WORST), "at 5/6 there's only the live left")
