## Last Call in Liar's Dice: the drink rules (rulebook.gd), with the numbers behind each preset.
extends "../bar/bar_rulebook.gd"

const Pot = preload("pot.gd")

## The bluffing ones, in the order the referee tries them: one a hand.
const ORDER := [
	Pot.RULE, "bullseye", "bald_faced_lie", "lie_detector", "long_shot", "dead_on", "poker_face",
	"moonshine", "liquid_courage", "round_on_the_house", "pour_one_out", "flatline", "last_orders", "last_rites", "first_blood", "pickpocket", "clean_sweep", "by_a_thread", "closing_time",
]

const INFO := {
	Pot.RULE: {
		"title": "THE POT", "who": "pot", "each": "raise",
		"desc": "Whoever loses the hand drinks the pot. Opening is free.",
	},
	"bullseye": {
		"title": "BULLSEYE", "who": "handout",
		"desc": "Call Spot On, and it is: hand out drinks.",
	},
	"bald_faced_lie": {
		"title": "BALD-FACED LIE", "who": "subject",
		"desc": "Get caught bidding a number you have none of (ones count).",
	},
	"lie_detector": {
		"title": "LIE DETECTOR", "who": "handout",
		"desc": "Catch your second liar in a round: hand out drinks.",
	},
	"long_shot": {
		"title": "LONG SHOT", "who": "others",
		"desc": "Get called on a very unlikely bid, and it's true.",
	},
	"dead_on": {
		"title": "DEAD ON", "who": "handout",
		"desc": "Get called on a bid that's exactly right, not one die more: hand out drinks.",
	},
	"poker_face": {
		"title": "POKER FACE", "who": "handout",
		"desc": "Bid a number you have none of (ones count), get raised instead of called, and don't lose the hand: hand out drinks.",
	},
}

const DIALS := [{
	"id": "long_shot_threshold", "title": "LONG SHOT UNDER: %d%%", "default": 0.25,
	"steps": [0.1, 0.15, 0.2, 0.25, 0.3, 0.35],
	"help": "Long Shot needs the odds of the bid to be below this, for someone who hasn't seen any dice.",
}]


func ids() -> Array:
	return ORDER


func info(id: String) -> Dictionary:
	return INFO[id] if INFO.has(id) else super(id)


func dials() -> Array:
	return DIALS


## The default, balanced like the other gamemodes': one to one and a half drinks (12 sips each) and about one shot per player
## per game of three rounds, at four players and two charges (bots raise more than people do, so they drink more). After changing a number here, check the
## average with tools/balance.ps1 -Mode liars_dice.
func standard() -> Dictionary:
	var r := common()
	r.erase("took_a_live") # every hand ends with one: that's what the pot is for
	r.erase("smokers_cough") # no cigarettes here: the drinks take their place
	r.erase("self_own") # and nothing to invert
	r.pickpocket.enabled = false # adrenaline turns up all the time with so few kinds of item
	r.merge({
		Pot.RULE: a_sip_every(2), # people call early: a hand has one or two raises
		"bullseye": rule(true, Drinks.SIP, 2),
		"bald_faced_lie": rule(true, Drinks.SIP, 2),
		"lie_detector": rule(true, Drinks.SIP, 1),
		"long_shot": rule(true, Drinks.SIP, 1),
		"dead_on": rule(true, Drinks.SIP, 1),
		"poker_face": rule(true, Drinks.SIP, 1),
	})
	return r


func casual() -> Dictionary:
	var r := eased(standard())
	r[Pot.RULE] = a_sip_every(3)
	r.long_shot.enabled = false
	r.poker_face.enabled = false
	r.dead_on.enabled = false
	for id in ["bullseye", "bald_faced_lie", "lie_detector"]:
		r[id].count = 1
	return r


func degenerate() -> Dictionary:
	var r := pushed(standard())
	r.bald_faced_lie = rule(true, Drinks.CHUG)
	r.lie_detector = rule(true, Drinks.SHOT, 1)
	return r
