class_name Artefact
extends RefCounted
## Artefacts: free cards with a special effect, found on the world map (A1). Port of
## prototype/artefacts.py. You start a run with none. The map holds artefacts to pick up
## (only the Lens of Truth so far: one per biome, on one branch of the road; skipped if you
## already have it). Found artefacts stay for the whole run and can be used once per poker
## game ("recharge": 1). In a fight they are also in your pouch (the Pouch button, A2).
##
## To add one: add an entry to ARTEFACT_TYPES and a branch in apply().
## "target" says what it works on:
##   "table"      - the poker game being played (the target is the PokerGame)

var name: String
var description: String
var target: String
var effect: String
var recharge := 0     # 0: one use, then it vanishes
var charge := 0       # poker games until it's ready again
var used := false

const LENS_OF_TRUTH := {"name": "Lens of Truth", "effect": "lens_of_truth", "target": "table",
	"recharge": 1, "description": "Reveals every table card still to come this poker game. Once per poker game."}
const ARTEFACT_TYPES := [LENS_OF_TRUTH]  # the ones the map can hold


func _init(artefact_type: Dictionary) -> void:
	name = artefact_type["name"]
	description = artefact_type["description"]
	target = artefact_type["target"]
	effect = artefact_type["effect"]
	recharge = artefact_type.get("recharge", 0)


static func find(artefact_type: Dictionary, owned: Array, log: Array) -> bool:
	# A map pickup: the artefact joins `owned` (your Artefacts) unless you already have one
	# of that kind. Returns true if it was new.
	if owned.any(func(a): return a.name == artefact_type["name"]):
		return false
	owned.append(Artefact.new(artefact_type))
	log.append("You find the %s! %s" % [artefact_type["name"], artefact_type["description"]])
	return true


func ready() -> bool:
	return not used and charge == 0


func tick() -> void:
	# Called at the start of every poker game: recharging artefacts count down.
	charge = max(0, charge - 1)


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
	return false
