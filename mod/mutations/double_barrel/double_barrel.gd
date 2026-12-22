## Double Barrel: the shotgun becomes a side-by-side, one live and one blank, and you pick the barrel.
extends "../../sdk/mutation.gd"

const INFO := {
	"id": "double_barrel", "title": "DOUBLE BARREL", "default": false, "everyone": true,
	"about": "Two shells a load: one live, one blank. Pick the barrel. Fast rounds. Every player needs the mod.",
}
const ADAPTERS := {"buckshot": preload("buckshot/adapter.gd")}


func banner() -> Dictionary:
	return {"tag": "", "lines": ["ONE LIVE, ONE BLANK", "PICK A BARREL WITH THE WHEEL OR Q / E"]}
