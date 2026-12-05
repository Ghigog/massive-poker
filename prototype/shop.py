"""The shops between bosses. Upgrades cost chips: the same chips you bet with, so every
upgrade makes your stack smaller. Bosses drop chips when beaten, and enemy units your
units kill sometimes drop a few (the chance is "loot" in units.py).
"""

import random

import units

BOSS_LOOT = 250         # chips every defeated boss drops
NEW_BOSS_CHIPS = 500    # chips you get when each boss after the first appears (a fresh stake)
BOSS_CHIPS = 800        # the first boss's chips...
BOSS_CHIPS_GROWTH = 100 # ...and how many more each later boss brings (was 200: too many)

# The shop (part B #3): general upgrades, each bought once (Bigger Camp up to twice, dearer
# the second time: "prices"). You can buy as many different ones as you can afford.
# Costs are in chips. upgrades[key] adds up "value" for every purchase.
HERO_ITEMS = [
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
DWARF_SHOP_FROM_BOSS = 2
PIETR_DWARF_ITEMS = [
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
GOBLIN_DWARF_ITEMS = [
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
DWARF_ITEMS = {"pietr": PIETR_DWARF_ITEMS, "goblin_king": GOBLIN_DWARF_ITEMS}
SHOP_OFFER = 3          # items the hero shop and the Dwarf Shop show per visit


def offer(items):
    """The items a shop shows this visit: SHOP_OFFER random ones, in list order."""
    picked = random.sample(items, min(SHOP_OFFER, len(items)))
    return [item for item in items if item in picked]

# every upgrade, for counting what you own
SHOP_ITEMS = HERO_ITEMS + PIETR_DWARF_ITEMS + GOBLIN_DWARF_ITEMS


def upgraded(unit_type, upgrades):
    """A copy of a unit type with your upgrades added: its own (e.g. gnome_attack), then the
    shop's percentages for all units (unit_atk_pct, unit_hp_pct)."""
    boosted = dict(unit_type)
    key = unit_type.get("base_key", unit_type.get("key", ""))  # variants share upgrades
    for stat in ("attack", "hp", "bite"):
        if stat in boosted:
            boosted[stat] += upgrades.get(f"{key}_{stat}", 0)
            pct = upgrades.get("unit_hp_pct" if stat == "hp" else "unit_atk_pct", 0)
            boosted[stat] = boosted[stat] * (100 + pct) // 100
    if unit_type.get("ability") == "rebirth":
        boosted["rebirth"] = units.REBIRTH_CHANCE + upgrades.get(f"{key}_rebirth", 0)
    return boosted


# ---------- Run structure ----------
# A biome has BOSSES_PER_BIOME bosses; the last one is the final boss (more HP, more loot).
# Beat it and you go on to the next biome, where everything ramps up. Boss levels keep
# counting (boss 7 is the first boss of biome 2). Biome 1 is the ~1 hour run.
BOSSES_PER_BIOME = 6
BOSS_HP = 150           # every boss of biome 1 (your hero has rules.PLAYER_HP = 200)
FINAL_BOSS_HP = 1.5     # the final boss has this much more HP...
FINAL_BOSS_LOOT = 750   # ...and drops these chips instead of BOSS_LOOT
BIOME_RAMP = 1.25       # every biome after the first multiplies boss HP by this


def biome(level):
    return (level - 1) // BOSSES_PER_BIOME + 1


def boss_in_biome(level):
    """1 to BOSSES_PER_BIOME: which boss of its biome this level is."""
    return (level - 1) % BOSSES_PER_BIOME + 1


def is_final_boss(level):
    return boss_in_biome(level) == BOSSES_PER_BIOME


def boss_hp(level):
    """BOSS_HP for every boss of the first biome (the boss's growing army is the ramp; more
    HP made fights too long), more for the final boss and in later biomes."""
    hp = BOSS_HP * BIOME_RAMP ** (biome(level) - 1)
    if is_final_boss(level):
        hp *= FINAL_BOSS_HP
    return int(hp)


def boss_loot(level):
    return FINAL_BOSS_LOOT if is_final_boss(level) else BOSS_LOOT


def enemy_starting_mana(level):
    """Extra mana for the boss's deployment pool (on top of rules.starting_pool):
    50 fewer at boss 1, catching up by 25 per boss (sim: Gnomes vs Goblins at boss 1 is a
    mirror match, and the boss needs this small handicap there)."""
    return (level - 1) * 25 - 50


def boss_chips(level):
    return BOSS_CHIPS + (level - 1) * BOSS_CHIPS_GROWTH


def times_bought(item, upgrades):
    return upgrades.get(item["key"], 0) // item["value"]


def can_buy(item, upgrades):
    """Shop items are one-time ("limit": 1, Bigger Camp 2); Dwarf Shop items repeat."""
    limit = item.get("limit", 1 if item in HERO_ITEMS else 99)
    return times_bought(item, upgrades) < limit


def price(item, upgrades):
    """What the item costs now: Bigger Camp costs more the second time."""
    if "prices" in item:
        return item["prices"][min(times_bought(item, upgrades), len(item["prices"]) - 1)]
    return item["cost"]


def troop_cap(upgrades):
    return units.MAX_TROOPS + upgrades.get("troop_cap", 0)


def buy_upgrade(item, chips, upgrades, log):
    """Pay chips for an upgrade. You must keep at least 1 chip. Returns chips left."""
    if not can_buy(item, upgrades):
        log.append(f"You already have {item['name']}.")
        return chips
    cost = price(item, upgrades)
    if chips <= cost:
        log.append("Not enough chips (you need to keep at least 1 chip).")
        return chips
    upgrades[item["key"]] = upgrades.get(item["key"], 0) + item["value"]
    log.append(f"Bought {item['name']} ({item['description']})")
    return chips - cost
