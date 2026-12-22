## What the revolver sounds like, in layers (sdk/fx/sound_layers.gd) of the game's own recordings: its
## latches, clicks and shells, sharper and higher than on the shotgun because everything's smaller.
extends RefCounted

const Layers = preload("../../../sdk/fx/sound_layers.gd")

const A := "res://audio/"
const M := "res://multiplayer/audio/main audio/"
const X := "res://multiplayer/audio/misc audio/"

##   tick    one chamber going past as it spins (its own pitch and loudness come from the speed)
##   index   one chamber turning into place as the hammer comes back
const LAYERS := {
	"cock": [[0.0, A + "gun foley5.ogg", 0.135, 0.06, 1.15, 13.0], [0.11, A + "gun foley5.ogg", 0.255, 0.16, 1.12, 11.0]],
	"fall": [[0.0, M + "mp_dry fire0.wav", 0.005, 0.16, 1.28, -5.0]],
	"release": [[0.0, A + "briefcase latch2.ogg", 0.0, 0.0, 1.25, -1.0]],
	"open": [[0.02, A + "rack shotgun_back.ogg", 0.1, 0.09, 1.5, -13.0], [0.17, A + "shell latch2.ogg", 0.262, 0.16, 1.22, -7.0]],
	"shut": [[0.0, A + "rack shotgun_forward.ogg", 0.03, 0.05, 1.45, -9.0], [0.1, A + "shell latch2.ogg", 0.262, 0.16, 1.05, -3.0], [0.108, A + "briefcase latch2.ogg", 0.034, 0.0, 1.05, 1.0]],
	"tick": [[0.0, A + "pick up inverter.ogg", 0.228, 0.03, 1.25, 9.0]],
	"index": [[0.0, A + "gun foley2.ogg", 0.165, 0.05, 1.2, 12.0]],
	"insert": [[0.0, A + "load single shell.ogg", 0.03, 0.0, 1.45, -5.0]],
	"eject": [[0.0, A + "rack shotgun_back.ogg", 0.09, 0.1, 1.55, -7.0], [0.14, A + "gun foley5.ogg", 0.255, 0.1, 1.4, 8.0]],
	"pick": [[0.0, A + "gun foley2.ogg", 0.03, 0.0, 1.0, 14.0], [0.05, A + "gun foley5.ogg", 0.06, 0.12, 1.1, 8.0]],
}

## The bang: the game's own shots are a shotgun's, long and low. Up in pitch they're a pistol's, and
## its short dry crack goes on top.
const BANGS := 12
const BANG := M + "mp_gun fire%d.ogg"
const CRACK := X + "mp_gunshot_blank.wav"
const BANG_PITCH := 1.55
const BANG_DB := 1.0
const CRACK_DB := -7.0
const DROPS := 12
const DROP := M + "mp_shell drop%d.ogg" # little cases: higher and quieter
const DROP_PITCH := 1.55
const DROP_DB := -11.0

var bus := &"Master"
var volume_db := 5.0
var _streams := {}


## False if the game's files aren't where they were: the gun is silent then.
func setup(assets: String) -> bool:
	_streams = Layers.load_all(LAYERS, assets)
	if _streams.is_empty():
		return false
	for file in range(BANGS).map(func(i): return BANG % i) + range(DROPS).map(func(i): return DROP % i) + [CRACK]:
		_streams[file] = Layers.load_one(file, assets)
		if _streams[file] == null:
			_streams = {}
			return false
	return true


func play(parent: Node, name: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.is_empty():
		Layers.play(parent, _streams, LAYERS[name], volume_db + db, bus, pitch)


func bang(parent: Node) -> void:
	if _streams.is_empty():
		return
	Layers.speak(parent, _streams[BANG % (randi() % BANGS)], volume_db + BANG_DB, BANG_PITCH * randf_range(0.97, 1.03), bus)
	Layers.speak(parent, _streams[CRACK], volume_db + CRACK_DB, 0.9, bus)


func drop(parent: Node) -> void:
	if not _streams.is_empty():
		Layers.speak(parent, _streams[DROP % (randi() % DROPS)], volume_db + DROP_DB, DROP_PITCH * randf_range(0.93, 1.08), bus)
