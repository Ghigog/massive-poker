class_name Shop
extends RefCounted
## The shop between bosses, and boss scaling. Port of prototype/shop.py.
## Upgrades cost essence, a rare resource dropped by bosses and some enemy units.

const BOSS_ESSENCE := 3          # essence every defeated boss drops
const BOSS_CHIPS := 800          # the first boss's chips...
const BOSS_CHIPS_GROWTH := 200   # ...and how many more each later boss brings

# Costs are in essence (1 to 5): it should feel special.
# The essence shop opens after every boss: upgrades for you, the hero.
const ESSENCE_ITEMS := [
	{"name": "Combat Training", "cost": 1, "key": "point_bonus", "value": 5,
		"description": "+5% points from scoring hands"},
	{"name": "Healthy Breakfast", "cost": 2, "key": "max_hp", "value": 10,
		"description": "+10 maximum HP"},
]

# The Dwarf Shop is a stop on the road after every boss from boss 2: upgrades for your units.
const DWARF_SHOP_FROM_BOSS := 2
const DWARF_ITEMS := [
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

const SHOP_ITEMS := ESSENCE_ITEMS + DWARF_ITEMS  # every upgrade, for counting what you own


static func boss_hp(level: int) -> int:
	return int(125 * pow(1.20, level - 1))  # boss 1 has 125 HP (sim: ~10 poker games), +20% per boss


static func enemy_starting_points(level: int) -> int:
	return (level - 1) * 25


static func boss_chips(level: int) -> int:
	return BOSS_CHIPS + (level - 1) * BOSS_CHIPS_GROWTH


static func buy_upgrade(item: Dictionary, essence: int, upgrades: Dictionary, log: Array) -> int:
	if essence < item["cost"]:
		log.append("Not enough essence.")
		return essence
	upgrades[item["key"]] += item["value"]
	log.append("Bought %s (%s)" % [item["name"], item["description"]])
	return essence - item["cost"]
