class_name Shop
extends RefCounted
## The shop between bosses, and boss scaling. Port of prototype/shop.py.
## Upgrades cost chips, the same chips you bet with. Bosses drop chips when beaten, and
## enemy units your units kill sometimes drop a few (the chance is "loot" in units.gd).

const BOSS_LOOT := 250           # chips every defeated boss drops
const NEW_BOSS_CHIPS := 500      # chips you get when each boss after the first appears (a fresh stake)
const BOSS_CHIPS := 800          # the first boss's chips...
const BOSS_CHIPS_GROWTH := 100   # ...and how many more each later boss brings (was 200: too many)

# The shop (part B #3): general upgrades, each bought once (Bigger Camp up to twice, dearer
# the second time: "prices"). You can buy as many different ones as you can afford.
# Costs are in chips. upgrades[key] adds up "value" for every purchase.
const HERO_ITEMS := [
	{"name": "Combat Training", "cost": 300, "key": "mana_bonus", "value": 10,
		"description": "+10% mana from scoring hands"},
	{"name": "Healthy Breakfast", "cost": 300, "key": "max_hp", "value": 40,
		"description": "+40 maximum HP"},
	{"name": "Thick Hides", "cost": 600, "key": "unit_hp_pct", "value": 10,
		"description": "+10% HP for all your units"},
	{"name": "Sharp Steel", "cost": 600, "key": "unit_atk_pct", "value": 10,
		"description": "+10% ATK for all your units"},
	{"name": "Magic Mushroom", "cost": 500, "key": "mushroom", "value": 1,
		"description": "Blocks the next attack on your hero, once per boss fight"},
	{"name": "Bigger Camp", "cost": 800, "prices": [800, 1500], "limit": 2, "key": "troop_cap",
		"value": 1, "description": "+1 troop on the field"},
]

# The Dwarf Shop is a stop on the road after every boss from boss 2: upgrades for your units.
# The dwarves sell to anyone: each hero gets upgrades for its own troops.
const DWARF_SHOP_FROM_BOSS := 2
const PIETR_DWARF_ITEMS := [
	{"name": "Pointier Hats", "cost": 100, "key": "gnome_attack", "value": 6,
		"description": "+6 Gnome attack"},
	{"name": "Gnome Beards", "cost": 150, "key": "gnome_hp", "value": 3,
		"description": "+3 Gnome HP (the beard absorbs it)"},
	{"name": "Leaf Armour", "cost": 150, "key": "archer_hp", "value": 4,
		"description": "+4 Elven Archer HP"},
	{"name": "Fancier Arrows", "cost": 200, "key": "archer_attack", "value": 12,
		"description": "+12 Elven Archer attack"},
	{"name": "Phoenix Flames", "cost": 200, "key": "phoenix_attack", "value": 12,
		"description": "+12 Phoenix attack"},
	{"name": "Phoenix Ashes", "cost": 250, "key": "phoenix_rebirth", "value": 10,
		"description": "+10% rebirth chance"},
	{"name": "Polished Shell", "cost": 100, "key": "turtle_hp", "value": 10,
		"description": "+10 Turtle HP (and a fine monocle shine)"},
]
const GOBLIN_DWARF_ITEMS := [
	{"name": "Stronger Grog", "cost": 100, "key": "goblin_attack", "value": 6,
		"description": "+6 Inebriated Goblin attack"},
	{"name": "Iron Helmets", "cost": 150, "key": "goblin_hp", "value": 3,
		"description": "+3 Inebriated Goblin HP (dented, but helmets)"},
	{"name": "Spare Bones", "cost": 150, "key": "skelly_hp", "value": 4,
		"description": "+4 Mr Skelly HP"},
	{"name": "Heavier Wheel", "cost": 200, "key": "skelly_attack", "value": 5,
		"description": "+5 Mr Skelly wheel damage"},
	{"name": "Kondor Snacks", "cost": 150, "key": "kondor_hp", "value": 10,
		"description": "+10 Bulbous Kondor HP (more bulbous)"},
	{"name": "Sharper Beak", "cost": 200, "key": "kondor_bite", "value": 24,
		"description": "+24 Bulbous Kondor bite damage"},
	{"name": "Ruder Words", "cost": 100, "key": "harpy_hp", "value": 5,
		"description": "+5 Harpy HP (thicker skin from all that shouting)"},
]
const DWARF_ITEMS := {"pietr": PIETR_DWARF_ITEMS, "goblin_king": GOBLIN_DWARF_ITEMS}
const SHOP_OFFER := 3          # items the hero shop and the Dwarf Shop show per visit


static func offer(items: Array) -> Array:
	# The items a shop shows this visit: SHOP_OFFER random ones, in list order.
	var shuffled := items.duplicate()
	shuffled.shuffle()
	var picked := shuffled.slice(0, SHOP_OFFER)
	return items.filter(func(item): return item in picked)

# every upgrade, for counting what you own
const SHOP_ITEMS := HERO_ITEMS + PIETR_DWARF_ITEMS + GOBLIN_DWARF_ITEMS


static func upgraded(unit_type: Dictionary, upgrades: Dictionary) -> Dictionary:
	# A copy of a unit type with your upgrades added: its own (e.g. gnome_attack), then the
	# shop's percentages for all units (unit_atk_pct, unit_hp_pct).
	var boosted := unit_type.duplicate()
	var key: String = unit_type.get("base_key", unit_type.get("key", ""))  # variants share upgrades
	for stat in ["attack", "hp", "bite"]:
		if boosted.has(stat):
			boosted[stat] += upgrades.get(key + "_" + stat, 0)
			var pct: int = upgrades.get("unit_hp_pct" if stat == "hp" else "unit_atk_pct", 0)
			boosted[stat] = boosted[stat] * (100 + pct) / 100
	if unit_type.get("ability") == "rebirth":
		boosted["rebirth"] = Units.REBIRTH_CHANCE + upgrades.get(key + "_rebirth", 0)
	return boosted


# ---------- Run structure ----------
# A biome has BOSSES_PER_BIOME bosses; the last one is the final boss (more HP, more loot).
# Beat it and you go on to the next biome, where everything ramps up. Boss levels keep
# counting (boss 7 is the first boss of biome 2). Biome 1 is the ~1 hour run.
const BOSSES_PER_BIOME := 6
const BOSS_HP := 150          # every boss of biome 1 (your hero has Rules.PLAYER_HP = 200)
const FINAL_BOSS_HP := 1.5     # the final boss has this much more HP...
const FINAL_BOSS_LOOT := 750   # ...and drops these chips instead of BOSS_LOOT
const BIOME_RAMP := 1.25       # every biome after the first multiplies boss HP by this


static func biome(level: int) -> int:
	return (level - 1) / BOSSES_PER_BIOME + 1


static func boss_in_biome(level: int) -> int:
	# 1 to BOSSES_PER_BIOME: which boss of its biome this level is.
	return (level - 1) % BOSSES_PER_BIOME + 1


static func is_final_boss(level: int) -> bool:
	return boss_in_biome(level) == BOSSES_PER_BIOME


static func boss_hp(level: int) -> int:
	# BOSS_HP for every boss of the first biome (the boss's growing army is the ramp; more
	# HP made fights too long), more for the final boss and in later biomes.
	var hp := BOSS_HP * pow(BIOME_RAMP, biome(level) - 1)
	if is_final_boss(level):
		hp *= FINAL_BOSS_HP
	return int(hp)


static func boss_loot(level: int) -> int:
	return FINAL_BOSS_LOOT if is_final_boss(level) else BOSS_LOOT


static func enemy_starting_mana(level: int) -> int:
	# Extra mana for the boss's deployment pool (on top of Rules.starting_pool): 50 fewer
	# at boss 1, catching up by 25 per boss (Gnomes vs Goblins at boss 1 is a mirror match).
	return (level - 1) * 25 - 50


static func boss_chips(level: int) -> int:
	return BOSS_CHIPS + (level - 1) * BOSS_CHIPS_GROWTH


static func times_bought(item: Dictionary, upgrades: Dictionary) -> int:
	return upgrades.get(item["key"], 0) / item["value"]


static func can_buy(item: Dictionary, upgrades: Dictionary) -> bool:
	# Shop items are one-time ("limit": 1, Bigger Camp 2); Dwarf Shop items repeat.
	var limit: int = item.get("limit", 1 if item in HERO_ITEMS else 99)
	return times_bought(item, upgrades) < limit


static func price(item: Dictionary, upgrades: Dictionary) -> int:
	# What the item costs now: Bigger Camp costs more the second time.
	if item.has("prices"):
		return item["prices"][mini(times_bought(item, upgrades), item["prices"].size() - 1)]
	return item["cost"]


static func troop_cap(upgrades: Dictionary) -> int:
	return Units.MAX_TROOPS + upgrades.get("troop_cap", 0)


static func buy_upgrade(item: Dictionary, chips: int, upgrades: Dictionary, log: Array) -> int:
	# Pay chips for an upgrade. You must keep at least 1 chip. Returns chips left.
	if not can_buy(item, upgrades):
		log.append("You already have %s." % item["name"])
		return chips
	var cost := price(item, upgrades)
	if chips <= cost:
		log.append("Not enough chips (you need to keep at least 1 chip).")
		return chips
	upgrades[item["key"]] = upgrades.get(item["key"], 0) + item["value"]
	log.append("Bought %s (%s)" % [item["name"], item["description"]])
	return chips - cost
