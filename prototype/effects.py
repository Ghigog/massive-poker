"""Effect cards: the non-troop cards in a hero's collection (deck.py).

Each hero's collection is its 14 troops plus these 9 effect cards; both sides build a deck
of 20 from it. An effect card costs mana like a troop and is gone once played (for that
boss fight). The effects themselves are played before a fight (see play_effect, D5/D6).

No print() or input(): messages go into a `log` list.

  target: what you click after the card (None: it works at once)
"""

EFFECT_CARDS = [
    {"name": "Hail", "key": "hail", "kind": "effect", "cost": 30, "target": None,
     "description": "3 damage to every enemy troop."},
    {"name": "Storm", "key": "storm", "kind": "effect", "cost": 40, "target": None,
     "description": "Enemy ranged troops skip the next fight."},
    {"name": "Gale", "key": "gale", "kind": "effect", "cost": 35, "target": None,
     "description": "Every enemy troop loses 1 charge: it attacks a fight later."},
    {"name": "Earthquake", "key": "earthquake", "kind": "effect", "cost": 30, "target": None,
     "description": "4 damage to every troop, on both sides."},
    {"name": "Firestorm", "key": "firestorm", "kind": "effect", "cost": 20, "target": None,
     "description": "6 damage to the enemy hero."},
    {"name": "Health Potion", "key": "potion", "kind": "effect", "cost": 25, "target": "your troop",
     "description": "Heal one of your troops to full HP."},
    {"name": "Jungle Juice", "key": "juice", "kind": "effect", "cost": 40, "target": None,
     "description": "Your melee troops deal +50% damage in the next fight (berserk)."},
    {"name": "Protective Wall", "key": "wall", "kind": "effect", "cost": 40, "target": None,
     "description": "A 20 HP wall with Taunt for the next fight. Doesn't attack, doesn't count "
                    "toward your 4 troops."},
    {"name": "Chips to Mana", "key": "chips_to_mana", "kind": "effect", "cost": 0, "target": None,
     "description": "Trade 10 chips for 5 mana."},
]
HAIL, STORM, GALE, EARTHQUAKE, FIRESTORM, POTION, JUICE, WALL, CHIPS_TO_MANA = EFFECT_CARDS
