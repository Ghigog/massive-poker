"""The shop between bosses. Upgrades cost essence, a rare resource.

Essence drops from defeated bosses, and sometimes from enemy units your units kill
(the drop chance is set per unit in units.py).
"""

import units

BOSS_ESSENCE = 3        # essence every defeated boss drops
BOSS_CHIPS = 800        # the first boss's chips...
BOSS_CHIPS_GROWTH = 200 # ...and how many more each later boss brings

# Costs are in essence (1 to 5): it should feel special.
# The essence shop opens after every boss: upgrades for you, the hero.
ESSENCE_ITEMS = [
    {"name": "Combat Training", "cost": 1, "key": "point_bonus", "value": 5,
     "description": "+5% points from scoring hands"},
    {"name": "Healthy Breakfast", "cost": 2, "key": "max_hp", "value": 10,
     "description": "+10 maximum HP"},
]

# The Dwarf Shop is a stop on the road after every boss from boss 2: upgrades for your units.
# The dwarves sell to anyone: each hero gets upgrades for its own troops.
DWARF_SHOP_FROM_BOSS = 2
PIETR_DWARF_ITEMS = [
    {"name": "Pointier Hats", "cost": 2, "key": "gnome_attack", "value": 1,
     "description": "+1 Gnome attack"},
    {"name": "Gnome Beards", "cost": 3, "key": "gnome_hp", "value": 3,
     "description": "+3 Gnome HP (the beard absorbs it)"},
    {"name": "Leaf Armour", "cost": 3, "key": "archer_hp", "value": 4,
     "description": "+4 Elven Archer HP"},
    {"name": "Fancier Arrows", "cost": 4, "key": "archer_attack", "value": 2,
     "description": "+2 Elven Archer attack"},
    {"name": "Phoenix Flames", "cost": 4, "key": "phoenix_attack", "value": 2,
     "description": "+2 Phoenix attack"},
    {"name": "Phoenix Ashes", "cost": 5, "key": "phoenix_rebirth", "value": 10,
     "description": "+10% rebirth chance"},
    {"name": "Polished Shell", "cost": 2, "key": "turtle_hp", "value": 10,
     "description": "+10 Turtle HP (and a fine monocle shine)"},
]
GOBLIN_DWARF_ITEMS = [
    {"name": "Stronger Grog", "cost": 2, "key": "goblin_attack", "value": 1,
     "description": "+1 Inebriated Goblin attack"},
    {"name": "Iron Helmets", "cost": 3, "key": "goblin_hp", "value": 3,
     "description": "+3 Inebriated Goblin HP (dented, but helmets)"},
    {"name": "Spare Bones", "cost": 3, "key": "skelly_hp", "value": 4,
     "description": "+4 Mr Skelly HP"},
    {"name": "Heavier Wheel", "cost": 4, "key": "skelly_attack", "value": 1,
     "description": "+1 Mr Skelly wheel damage"},
    {"name": "Kondor Snacks", "cost": 3, "key": "kondor_hp", "value": 10,
     "description": "+10 Bulbous Kondor HP (more bulbous)"},
    {"name": "Sharper Beak", "cost": 4, "key": "kondor_bite", "value": 4,
     "description": "+4 Bulbous Kondor bite damage"},
    {"name": "Ruder Words", "cost": 2, "key": "harpy_hp", "value": 5,
     "description": "+5 Harpy HP (thicker skin from all that shouting)"},
]
DWARF_ITEMS = {"pietr": PIETR_DWARF_ITEMS, "goblin_king": GOBLIN_DWARF_ITEMS}

# every upgrade, for counting what you own
SHOP_ITEMS = ESSENCE_ITEMS + PIETR_DWARF_ITEMS + GOBLIN_DWARF_ITEMS


def upgraded(unit_type, upgrades):
    """A copy of a unit type with your shop upgrades added (e.g. gnome_attack)."""
    boosted = dict(unit_type)
    key = unit_type.get("key", "")
    for stat in ("attack", "hp", "bite"):
        if stat in boosted:
            boosted[stat] += upgrades.get(f"{key}_{stat}", 0)
    if unit_type.get("ability") == "rebirth":
        boosted["rebirth"] = units.REBIRTH_CHANCE + upgrades.get(f"{key}_rebirth", 0)
    return boosted


def boss_hp(level):
    return int(125 * (1.20 ** (level - 1)))  # boss 1 has 125 HP (sim: ~10 poker games), +20% per boss


def enemy_starting_points(level):
    """Extra points for the boss's deployment pool (on top of rules.starting_pool):
    50 fewer at boss 1, catching up by 25 per boss (sim: Gnomes vs Goblins at boss 1 is a
    mirror match, and the boss needs this small handicap there)."""
    return (level - 1) * 25 - 50


def boss_chips(level):
    return BOSS_CHIPS + (level - 1) * BOSS_CHIPS_GROWTH


def buy_upgrade(item, essence, upgrades, log):
    if essence < item["cost"]:
        log.append("Not enough essence.")
        return essence

    upgrades[item["key"]] += item["value"]

    log.append(
        f"Bought {item['name']} ({item['description']})"
    )

    return essence - item["cost"]