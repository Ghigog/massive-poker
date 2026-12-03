class_name Shop
extends RefCounted
## The shop between bosses, and boss scaling. Port of prototype/shop.py.
## Upgrades cost chips, the same chips you bet with. Bosses drop chips when beaten, and
## enemy units your units kill sometimes drop a few (the chance is "loot" in units.gd).

const BOSS_LOOT := 150           # chips every defeated boss drops
const BOSS_CHIPS := 800          # the first boss's chips...
const BOSS_CHIPS_GROWTH := 200   # ...and how many more each later boss brings

# Costs are in chips (50 to 250). The hero shop opens after every boss: upgrades for you.
const HERO_ITEMS := [
	{"name": "Combat Training", "cost": 50, "key": "point_bonus", "value": 5,
		"description": "+5% points from scoring hands"},
	{"name": "Healthy Breakfast", "cost": 100, "key": "max_hp", "value": 10,
		"description": "+10 maximum HP"},
]

# The Dwarf Shop is a stop on the road after every boss from boss 2: upgrades for your units.
# The dwarves sell to anyone: each hero gets upgrades for its own troops.
const DWARF_SHOP_FROM_BOSS := 2
const PIETR_DWARF_ITEMS := [
	{"name": "Pointier Hats", "cost": 100, "key": "gnome_attack", "value": 1,
		"description": "+1 Gnome attack"},
	{"name": "Gnome Beards", "cost": 150, "key": "gnome_hp", "value": 3,
		"description": "+3 Gnome HP (the beard absorbs it)"},
	{"name": "Leaf Armour", "cost": 150, "key": "archer_hp", "value": 4,
		"description": "+4 Elven Archer HP"},
	{"name": "Fancier Arrows", "cost": 200, "key": "archer_attack", "value": 2,
		"description": "+2 Elven Archer attack"},
	{"name": "Phoenix Flames", "cost": 200, "key": "phoenix_attack", "value": 2,
		"description": "+2 Phoenix attack"},
	{"name": "Phoenix Ashes", "cost": 250, "key": "phoenix_rebirth", "value": 10,
		"description": "+10% rebirth chance"},
	{"name": "Polished Shell", "cost": 100, "key": "turtle_hp", "value": 10,
		"description": "+10 Turtle HP (and a fine monocle shine)"},
]
const GOBLIN_DWARF_ITEMS := [
	{"name": "Stronger Grog", "cost": 100, "key": "goblin_attack", "value": 1,
		"description": "+1 Inebriated Goblin attack"},
	{"name": "Iron Helmets", "cost": 150, "key": "goblin_hp", "value": 3,
		"description": "+3 Inebriated Goblin HP (dented, but helmets)"},
	{"name": "Spare Bones", "cost": 150, "key": "skelly_hp", "value": 4,
		"description": "+4 Mr Skelly HP"},
	{"name": "Heavier Wheel", "cost": 200, "key": "skelly_attack", "value": 1,
		"description": "+1 Mr Skelly wheel damage"},
	{"name": "Kondor Snacks", "cost": 150, "key": "kondor_hp", "value": 10,
		"description": "+10 Bulbous Kondor HP (more bulbous)"},
	{"name": "Sharper Beak", "cost": 200, "key": "kondor_bite", "value": 4,
		"description": "+4 Bulbous Kondor bite damage"},
	{"name": "Ruder Words", "cost": 100, "key": "harpy_hp", "value": 5,
		"description": "+5 Harpy HP (thicker skin from all that shouting)"},
]
const DWARF_ITEMS := {"pietr": PIETR_DWARF_ITEMS, "goblin_king": GOBLIN_DWARF_ITEMS}

# every upgrade, for counting what you own
const SHOP_ITEMS := HERO_ITEMS + PIETR_DWARF_ITEMS + GOBLIN_DWARF_ITEMS


static func upgraded(unit_type: Dictionary, upgrades: Dictionary) -> Dictionary:
	# A copy of a unit type with your shop upgrades added (e.g. gnome_attack).
	var boosted := unit_type.duplicate()
	var key: String = unit_type.get("key", "")
	for stat in ["attack", "hp", "bite"]:
		if boosted.has(stat):
			boosted[stat] += upgrades.get(key + "_" + stat, 0)
	if unit_type.get("ability") == "rebirth":
		boosted["rebirth"] = Units.REBIRTH_CHANCE + upgrades.get(key + "_rebirth", 0)
	return boosted


static func boss_hp(level: int) -> int:
	return int(125 * pow(1.20, level - 1))  # boss 1 has 125 HP (sim: ~10 poker games), +20% per boss


static func enemy_starting_points(level: int) -> int:
	# Extra points for the boss's deployment pool (on top of Rules.starting_pool): 50 fewer
	# at boss 1, catching up by 25 per boss (Gnomes vs Goblins at boss 1 is a mirror match).
	return (level - 1) * 25 - 50


static func boss_chips(level: int) -> int:
	return BOSS_CHIPS + (level - 1) * BOSS_CHIPS_GROWTH


static func buy_upgrade(item: Dictionary, chips: int, upgrades: Dictionary, log: Array) -> int:
	# Pay chips for an upgrade. You must keep at least 1 chip. Returns chips left.
	if chips <= item["cost"]:
		log.append("Not enough chips (you need to keep at least 1 chip).")
		return chips
	upgrades[item["key"]] += item["value"]
	log.append("Bought %s (%s)" % [item["name"], item["description"]])
	return chips - item["cost"]
