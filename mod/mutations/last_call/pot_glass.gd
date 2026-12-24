## The pot (pot.gd), as a glass on the table by your left hand: every sip that goes in fills it, and one drink is all it
## holds. What's in it is written on the table next to it.
extends Node3D

const Hud = preload("../../sdk/hud.gd")
const Table = preload("../../sdk/table.gd")
const Model = preload("../../sdk/fx/model.gd")
const Liquid = preload("../../sdk/fx/liquid.gd")
const Drinks = preload("drinks.gd")
const Pot = preload("pot.gd")

const DRINK := 12.0                         # sips
const PLACE := Vector3(7.75, 0.55, 5.85)     # in your own space (sdk/table.gd's seat_of()): the corner nobody uses
const TURN := 0.6                           # so you see its handle
const WORDS := Vector3(0.1, -0.02, 1.75)    # from there: in front of it, where your cards don't get
const PRINTED := Color(0.86, 0.8, 0.66)     # like what's on the table already
const BEER := [Color(0.70, 0.37, 0.0), Color(0.74, 0.59, 0.36)]
const FULL := 0.94
const LEAST := 0.14                         # one sip has to show
const SHINE := {"glass": Color(0.07, 0.075, 0.06), "thick": Color(0.10, 0.11, 0.09)} # the lamp hardly reaches its sides
const GLOW := 0.5
const POUR := 0.7

var session
var _pot: Pot
var _words := Label3D.new()
var _liquid: Liquid
var _count := -1
var _fill := 0.0


## `pot`: a new one, the gamemode's. The referee has its own.
func _init(with_session, pot: Pot) -> void:
	session = with_session
	_pot = pot
	hide()


func _ready() -> void:
	var meshes := Model.load_meshes(session.path("assets/pot.glb"))
	for name in ["mat", "glass"]:
		if not meshes.has(name):
			session.log_line("the pot's model couldn't be loaded")
			return
		var m := MeshInstance3D.new()
		m.mesh = meshes[name]
		m.rotation.y = TURN if name == "glass" else 0.0
		add_child(m)
		if name == "glass":
			for i in m.mesh.get_surface_count():
				var glass = m.mesh.surface_get_material(i)
				if glass is BaseMaterial3D and SHINE.has(glass.resource_name):
					glass.emission_enabled = true
					glass.emission = SHINE[glass.resource_name]
			var beer := Liquid.material(BEER[0], BEER[1], 1.0)
			beer.set_shader_parameter("glow", GLOW)
			beer.render_priority = -1 # under the glass; not see-through, or its bottom shows in it
			_liquid = Liquid.new()
			_liquid.pour_into(m, beer, 0.0)
	_words.font = Hud.font()
	_words.font_size = 57
	_words.pixel_size = 0.0088
	_words.outline_size = 0
	_words.modulate = PRINTED
	_words.position = WORDS
	_words.rotation = Vector3(-PI / 2, 0, 0)
	add_child(_words)


func _process(_delta: float) -> void:
	var p = session.table.props(session.table.local_socket()) if session.table.in_match() else null
	visible = p != null and _count >= 0
	if visible: # its front is towards you
		global_transform = Table.seat_of(p) * Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), PLACE)


## Something happened at the table. `rules`: the ones in play. The pot is gone between rounds.
func hear(event: Dictionary, rules: Dictionary) -> void:
	_pot.hear(event, rules)
	var rule: Dictionary = rules.get(Pot.RULE, {})
	if session.args.has("pot"): # testing: as if it had so many sips in it
		show_pot(Drinks.SIP, int(session.args.pot))
		return
	if event.type == "round_won" or not rule.get("enabled", false):
		show_pot("", -1)
	else:
		show_pot(rule.kind, _pot.count(rule))


## `count` of 0: nothing in it. Less than 0: there's no glass.
func show_pot(kind: String, count: int) -> void:
	if count == _count:
		return
	_count = count
	_words.text = Drinks.label(kind, count) if count > 0 else ""
	if _liquid == null or not is_inside_tree():
		return
	var full := lerpf(LEAST, FULL, minf(count / DRINK, 1.0) if kind in [Drinks.SIP, Drinks.WATER] else 1.0) if count > 0 else 0.0
	create_tween().tween_property(_liquid, "fill", full, POUR).set_trans(Tween.TRANS_SINE)
