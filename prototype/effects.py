"""Effect cards: the non-troop cards in a hero's collection (deck.py).

Each hero's collection is its 21 troops plus these 9 effect cards; both sides build a deck
of 20 or more from it. An effect card costs mana like a troop and is gone once played (for that
boss fight). The effects themselves are played before a fight (see play_effect, D5/D6).

No print() or input(): messages go into a `log` list.

  target: what you click after the card (None: it works at once)
"""
import units


EFFECT_CARDS = [
    {"name": "Hail", "key": "hail", "kind": "effect", "cost": 30, "target": None,
     "description": "8 damage to every enemy troop."},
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
                    "toward your 6 troops."},
    {"name": "Chips to Mana", "key": "chips_to_mana", "kind": "effect", "cost": 0, "target": None,
     "description": "Trade 10 chips for 5 mana."},
]
HAIL, STORM, GALE, EARTHQUAKE, FIRESTORM, POTION, JUICE, WALL, CHIPS_TO_MANA = EFFECT_CARDS

HAIL_DAMAGE = 8          # was 3: too little once troops had 12-90 HP
EARTHQUAKE_DAMAGE = 4
FIRESTORM_DAMAGE = 6
CHIPS_PAID, MANA_GOT = 10, 5   # Chips to Mana


def other(side):
    return "enemy" if side == "you" else "you"


def can_play(card, mana, side, armies, chips, target=None):
    """Whether `side` ("you" or "enemy") may play the effect card now. armies: {"you":
    army, "enemy": army}; chips: {"you": n, "enemy": n}; target: the troop it's played on
    (Health Potion)."""
    if mana < card["cost"]:
        return False
    if card["key"] == "chips_to_mana":
        return chips[side] > CHIPS_PAID  # keep at least 1 chip
    if card["key"] == "wall":
        return not any(u.ability == "wall" for u in armies[side])
    if card["key"] == "potion":
        return target is not None and target in armies[side] and target.ability != "wall"
    return True


def play_effect(card, mana, side, armies, chips, hps, log, owner, target=None):
    """`side` plays an effect card (check can_play first). hps: {"you": hero hp, "enemy":
    hero hp}, changed in place (Firestorm). owner: who plays it, for the log. The card
    costs card["cost"] mana. Returns the mana left."""
    mine, theirs = armies[side], armies[other(side)]
    key = card["key"]
    log.append(f"{owner} play{'' if owner == 'You' else 's'} {card['name']}!")
    if key == "hail":
        for unit in list(theirs):
            units.harm(unit, HAIL_DAMAGE, theirs, log, "Hail")
    elif key == "storm":
        for unit in theirs:
            if unit.role == "ranged":
                unit.stunned = True
                log.append(f"{unit.name} will be grounded by the storm next fight.")
    elif key == "gale":
        for unit in theirs:
            unit.charge = max(0, unit.charge - 1)
        log.append("A gale blows: every enemy troop loses 1 charge.")
    elif key == "earthquake":
        for army in (mine, theirs):
            for unit in list(army):
                units.harm(unit, EARTHQUAKE_DAMAGE, army, log, "The earthquake")
    elif key == "firestorm":
        hps[other(side)] -= FIRESTORM_DAMAGE
        log.append(f"Firestorm burns the enemy hero for {FIRESTORM_DAMAGE} damage!")
    elif key == "potion":
        target.hp = target.max_hp
        log.append(f"{target.name} drinks the potion: back to full HP ({target.max_hp}).")
    elif key == "juice":
        juiced = [u for u in mine if u.role == "melee"]
        for unit in juiced:
            unit.berserk = True
        log.append(f"{len(juiced)} melee troops go berserk on Jungle Juice: "
                   f"+{units.JUICE_BONUS}% damage next fight!")
    elif key == "wall":
        units.raise_wall(mine, log, "your" if owner == "You" else f"{owner}'s")
    elif key == "chips_to_mana":
        chips[side] -= CHIPS_PAID
        mana += MANA_GOT
        log.append(f"{CHIPS_PAID} chips become {MANA_GOT} mana.")
    return mana - card["cost"]


def ai_effect(card, mana, side, armies, chips):
    """Whether the AI wants to play this effect card now, and on what. Returns (play?,
    target). Simple rules: area damage when the enemy has several troops, Storm against
    ranged troops, the Potion on a badly hurt troop, Jungle Juice with 2+ melee troops,
    a Wall when the enemy has an army, Firestorm always, Chips to Mana when it's rich."""
    mine, theirs = armies[side], armies[other(side)]
    key = card["key"]
    if key == "potion":
        hurt = [u for u in mine if u.ability != "wall" and u.hp * 2 <= u.max_hp]
        target = max(hurt, key=lambda u: u.cost) if hurt else None
        return target is not None and can_play(card, mana, side, armies, chips, target), target
    if not can_play(card, mana, side, armies, chips):
        return False, None
    wants = {
        "hail": len(theirs) >= 2,
        "storm": any(u.role == "ranged" for u in theirs),
        "gale": len(theirs) >= 3,
        "earthquake": len(theirs) - len(mine) >= 2,
        "firestorm": True,
        "juice": sum(1 for u in mine if u.role == "melee") >= 2,
        "wall": len(theirs) >= 2,
        "chips_to_mana": chips[side] > 400,
    }
    return wants.get(key, False), None


def ai_play_effects(deck, mana, side, armies, chips, hps, log, owner):
    """An AI side plays the effect cards in its hand it wants (ai_effect), after its troops
    (units.ai_play). deck: its deck.Deck. Returns the mana left."""
    for card in [c for c in deck.hand if c.get("kind") == "effect"]:
        wanted, target = ai_effect(card, mana, side, armies, chips)
        if wanted:
            mana = play_effect(card, mana, side, armies, chips, hps, log, owner, target)
            deck.play(card)
    return mana
