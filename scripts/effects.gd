class_name Effects
extends RefCounted
## Effect cards: the non-troop cards in a hero's collection (troop_deck.gd). Port of
## prototype/effects.py.
##
## Each hero's collection is its 14 troops plus these 9 effect cards; both sides build a
## deck of 20 from it. An effect card costs mana like a troop and is gone once played (for
## that boss fight). The effects themselves are played before a fight (D5/D6).
##   target: what you click after the card (null: it works at once)

const HAIL := {"name": "Hail", "key": "hail", "kind": "effect", "cost": 30, "target": null,
	"description": "3 damage to every enemy troop."}
const STORM := {"name": "Storm", "key": "storm", "kind": "effect", "cost": 40, "target": null,
	"description": "Enemy ranged troops skip the next fight."}
const GALE := {"name": "Gale", "key": "gale", "kind": "effect", "cost": 35, "target": null,
	"description": "Every enemy troop loses 1 charge: it attacks a fight later."}
const EARTHQUAKE := {"name": "Earthquake", "key": "earthquake", "kind": "effect", "cost": 30, "target": null,
	"description": "4 damage to every troop, on both sides."}
const FIRESTORM := {"name": "Firestorm", "key": "firestorm", "kind": "effect", "cost": 20, "target": null,
	"description": "6 damage to the enemy hero."}
const POTION := {"name": "Health Potion", "key": "potion", "kind": "effect", "cost": 25, "target": "your troop",
	"description": "Heal one of your troops to full HP."}
const JUICE := {"name": "Jungle Juice", "key": "juice", "kind": "effect", "cost": 40, "target": null,
	"description": "Your melee troops deal +50% damage in the next fight (berserk)."}
const WALL := {"name": "Protective Wall", "key": "wall", "kind": "effect", "cost": 40, "target": null,
	"description": "A 20 HP wall with Taunt for the next fight. Doesn't attack, doesn't count toward your 4 troops."}
const CHIPS_TO_MANA := {"name": "Chips to Mana", "key": "chips_to_mana", "kind": "effect", "cost": 0, "target": null,
	"description": "Trade 10 chips for 5 mana."}
const EFFECT_CARDS := [HAIL, STORM, GALE, EARTHQUAKE, FIRESTORM, POTION, JUICE, WALL, CHIPS_TO_MANA]
