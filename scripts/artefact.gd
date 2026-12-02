class_name Artefact
extends RefCounted
## Artefacts: free, one-use cards that vanish after being played. Port of prototype/artefacts.py.
## You get ARTEFACTS_PER_BOSS at the start of every boss. Unused ones carry over.
##
## To add one: add an entry to ARTEFACT_TYPES and a branch in apply().
## "target" says what the player clicks before it works:
##   "back troop" - one of your back-row troops

const ARTEFACTS_PER_BOSS := 1

const ARTEFACT_TYPES := [
	{"name": "Forward March!", "effect": "forward_march", "target": "back troop",
		"description": "Move one of your troops from the back row to the front row."},
]

var name: String
var description: String
var target: String
var effect: String
var used := false


func _init(artefact_type: Dictionary) -> void:
	name = artefact_type["name"]
	description = artefact_type["description"]
	target = artefact_type["target"]
	effect = artefact_type["effect"]


static func new_artefacts(count := ARTEFACTS_PER_BOSS) -> Array:
	# Random artefacts for the start of a boss (only one type exists so far).
	var list := []
	for i in count:
		list.append(Artefact.new(ARTEFACT_TYPES.pick_random()))
	return list


func can_target(unit: Unit) -> bool:
	if target == "back troop":
		return unit.row == "back"
	return false


func play(unit: Unit, army: Array, log: Array) -> bool:
	# Uses the artefact on a unit. Returns true if it worked (and is now used up).
	if used or not can_target(unit):
		return false
	used = apply(unit, army, log)
	return used


func apply(unit: Unit, army: Array, log: Array) -> bool:
	match effect:
		"forward_march":
			# To the end of the front row, so it's hit after the troops already there
			unit.row = "front"
			army.erase(unit)
			army.append(unit)
			log.append("Forward March! The %s moves to the front row." % unit.name)
			return true
	return false
