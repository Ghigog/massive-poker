class_name Artefact
extends RefCounted
## Artefacts: free cards with a special effect. Port of prototype/artefacts.py.
## Most are one-use and vanish after being played: you get ARTEFACTS_PER_BOSS at the start
## of every boss, and unused ones carry over. Some recharge instead ("recharge": poker games
## until it can be used again), like the Lens of Truth you start with.
##
## To add one: add an entry to ARTEFACT_TYPES and a branch in apply().
## "target" says what it works on:
##   "back troop" - one of your back-row troops (the player clicks it)
##   "table"      - the poker game being played (the target is the PokerGame)

const ARTEFACTS_PER_BOSS := 1

const ARTEFACT_TYPES := [
	{"name": "Forward March!", "effect": "forward_march", "target": "back troop",
		"description": "Move one of your troops from the back row to the front row."},
]

var name: String
var description: String
var target: String
var effect: String
var recharge := 0     # 0: one use, then it vanishes
var charge := 0       # poker games until it's ready again
var used := false

const LENS_OF_TRUTH := {"name": "Lens of Truth", "effect": "lens_of_truth", "target": "table",
	"recharge": 10, "description": "Reveals every table card still to come this poker game. Recharges in 10 poker games."}


func _init(artefact_type: Dictionary) -> void:
	name = artefact_type["name"]
	description = artefact_type["description"]
	target = artefact_type["target"]
	effect = artefact_type["effect"]
	recharge = artefact_type.get("recharge", 0)


static func starting_artefacts() -> Array:
	# What you have at the start of a run.
	return [Artefact.new(LENS_OF_TRUTH)]


func ready() -> bool:
	return not used and charge == 0


func tick() -> void:
	# Called at the start of every poker game: recharging artefacts count down.
	charge = max(0, charge - 1)


static func new_artefacts(count := ARTEFACTS_PER_BOSS) -> Array:
	# Random artefacts for the start of a boss (only one type exists so far).
	var list := []
	for i in count:
		list.append(Artefact.new(ARTEFACT_TYPES.pick_random()))
	return list


func can_target(unit) -> bool:
	if target == "back troop":
		return unit is Unit and unit.row == "back"
	return false


func play(on, army: Array, log: Array) -> bool:
	# Uses the artefact on a unit or the poker game. Returns true if it worked.
	if not ready() or (target == "back troop" and not can_target(on)):
		return false
	if not apply(on, army, log):
		return false
	if recharge:
		charge = recharge
	else:
		used = true  # one-use: it vanishes
	return true


func apply(on, army: Array, log: Array) -> bool:
	match effect:
		"lens_of_truth":
			var hand: PokerGame = on
			if hand == null or hand.betting_done or hand.board.size() == 5:
				log.append("The Lens of Truth has nothing left to show.")
				return false
			hand.revealed = true
			log.append("The Lens of Truth shows the table to come: " + Rules.cards_text(hand.upcoming_board()))
			return true
		"forward_march":
			var unit: Unit = on
			# To the end of the front row, so it's hit after the troops already there
			unit.row = "front"
			army.erase(unit)
			army.append(unit)
			log.append("Forward March! The %s moves to the front row." % unit.name)
			return true
	return false
