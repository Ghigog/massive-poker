"""The shop between bosses. Upgrades cost essence, a rare resource.

Essence drops from defeated bosses, and sometimes from enemy units your units kill
(the drop chance is set per unit in units.py).
"""

BOSS_ESSENCE = 3        # essence every defeated boss drops
BOSS_CHIPS = 800        # the first boss's chips...
BOSS_CHIPS_GROWTH = 200 # ...and how many more each later boss brings

# Costs are in essence (1 to 5): it should feel special
SHOP_ITEMS = [
    {
        "name": "Combat Training",
        "cost": 1,
        "key": "point_bonus",
        "value": 5,
        "description": "+5% points from scoring hands"
    },

    {
        "name": "Healthy Breakfast",
        "cost": 2,
        "key": "max_hp",
        "value": 25,
        "description": "+25 maximum HP"
    },

    {
        "name": "Pointier Hats",
        "cost": 2,
        "key": "gnome_attack",
        "value": 1,
        "description": "+1 Gnome attack"
    },

    {
        "name": "Gnome Beards",
        "cost": 3,
        "key": "gnome_hp",
        "value": 3,
        "description": "+3 Gnome HP (the beard absorbs it)"
    },

    {
        "name": "Leaf Armour",
        "cost": 3,
        "key": "archer_hp",
        "value": 4,
        "description": "+4 Elven Archer HP"
    },

    {
        "name": "Fancier Arrows",
        "cost": 4,
        "key": "archer_attack",
        "value": 2,
        "description": "+2 Elven Archer attack"
    },

    {
        "name": "Phoenix Flames",
        "cost": 4,
        "key": "phoenix_attack",
        "value": 2,
        "description": "+2 Phoenix attack"
    },

    {
        "name": "Phoenix Ashes",
        "cost": 5,
        "key": "phoenix_rebirth",
        "value": 10,
        "description": "+10% rebirth chance"
    },
]


def boss_hp(level):
    return int(90 * (1.20 ** (level - 1)))  # 90: sim median ~11-14 poker games for boss 1 (alternating turns)


def enemy_starting_points(level):
    return (level - 1) * 25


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