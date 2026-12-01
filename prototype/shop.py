SHOP_ITEMS = [
    {
        "name": "Combat Training",
        "cost": 100,
        "key": "point_bonus",
        "value": 5,
        "description": "+5% points from scoring hands"
    },

    {
        "name": "Healthy Breakfast",
        "cost": 150,
        "key": "max_hp",
        "value": 25,
        "description": "+25 maximum HP"
    },

    {
        "name": "Goblin Spears",
        "cost": 200,
        "key": "goblin_attack",
        "value": 1,
        "description": "+1 Goblin attack"
    },

    {
        "name": "Goblin Drums",
        "cost": 250,
        "key": "goblin_hp",
        "value": 2,
        "description": "+2 Goblin HP"
    },

    {
        "name": "Knight Armour",
        "cost": 250,
        "key": "knight_hp",
        "value": 3,
        "description": "+3 Knight HP"
    },

    {
        "name": "Knight Training",
        "cost": 300,
        "key": "knight_attack",
        "value": 1,
        "description": "+1 Knight attack"
    },

    {
        "name": "Phoenix Flames",
        "cost": 350,
        "key": "phoenix_attack",
        "value": 2,
        "description": "+2 Phoenix attack"
    },

    {
        "name": "Phoenix Ashes",
        "cost": 400,
        "key": "phoenix_rebirth",
        "value": 10,
        "description": "+10% rebirth chance"
    },
]


def boss_hp(level):
    return int(30 * (1.20 ** (level - 1)))


def enemy_starting_points(level):
    return (level - 1) * 25


def buy_upgrade(item, chips, upgrades, log):
    if chips < item["cost"]:
        log.append("Not enough chips.")
        return chips

    upgrades[item["key"]] += item["value"]

    log.append(
        f"Bought {item['name']} ({item['description']})"
    )

    return chips - item["cost"]