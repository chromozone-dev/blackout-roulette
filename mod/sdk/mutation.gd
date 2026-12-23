## A change the host switches on or off, on top of whichever gamemode is played. One object per match.
##
## This holds what's the same in every gamemode; what differs is in its adapters (adapter.gd). To
## make one: extend this, add INFO and ADAPTERS, and list it in catalog.gd.
##
##   const INFO := {
##     id, title, about     what the menu shows
##     default              on until the host says otherwise
##     everyone             every player needs the mod, or it stays off for the match
##     off                  (optional) what the menu says when it's off
##   }
##   const ADAPTERS := {"buckshot": preload("buckshot/adapter.gd")}
extends RefCounted

var id := ""
var session        # sdk/session.gd
var adapter        # its adapter for the gamemode being played
var on := false    # in play this match (the host's word)


## The items it brings, if any: specs for sdk/gun/items/installer.gd.
static func new_items() -> Array:
	return []


## At the start of every match, in play or not: get ready what takes time. Can await.
func prepare() -> void:
	pass


## Another gamemode is being played after all: put away what prepare() added to the session.
func retire() -> void:
	pass


## Client: what the host should know about this machine. Any player: session.reports(id).
func report() -> Dictionary:
	return {}


## Host: who's here, or what they reported, changed. Decide what depends on it.
func on_roster() -> void:
	pass


## Host: the first round is about to start, and what's in play is final.
func begin() -> void:
	pass


## Host: what everyone should know. Sent whenever something changes; also what the F1 screen shows.
func share() -> Dictionary:
	return {}


## Client: the host's share().
func take(_shared: Dictionary) -> void:
	pass


## Client: something the host sent with session.send(id, alias, payload).
func receive(_alias: String, _payload: Dictionary) -> void:
	pass


## The card at the start of the match: tag goes next to the mod's name, lines go under it.
func banner() -> Dictionary:
	return {"tag": "", "lines": []}


## Host, at the start: something only the host needs to hear ("" for nothing).
func note() -> String:
	return ""


## The match is over; its results are up next.
func on_match_end() -> void:
	pass


## In the F1 screen, a page of its own (see ui/rules_menu.gd), or null.
static func menu_page():
	return null
