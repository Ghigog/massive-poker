"""The shops between bosses. Upgrades cost chips: the same chips you bet with, so every
upgrade makes your stack smaller. Bosses drop chips when beaten, and enemy units your
units kill sometimes drop a few (the chance is "loot" in units.py).
"""

import random

import artefacts
import units

# Chips each boss of a biome drops (part B #4: they grow with the shop prices): boss 1 to 6
BOSS_LOOT = [250, 500, 1000, 1000, 1500, 2000]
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

# Troop upgrades (part B #4): found at oases on the map, free (pick one of OASIS_CHOICES, or
# the artefact). They cover all 7 troops of each hero and apply to the troop's variants too
# (base_key). They can be taken again. (They used to be sold in the Dwarf Shop.)
OASIS_CHOICES = 2
PIETR_UPGRADES = [
    {"name": "Pointier Hats", "key": "gnome_attack", "value": 6, "description": "+6 Gnome attack"},
    {"name": "Gnome Beards", "key": "gnome_hp", "value": 3,
     "description": "+3 Gnome HP (the beard absorbs it)"},
    {"name": "Leaf Armour", "key": "archer_hp", "value": 4, "description": "+4 Elven Archer HP"},
    {"name": "Fancier Arrows", "key": "archer_attack", "value": 12,
     "description": "+12 Elven Archer attack"},
    {"name": "Phoenix Flames", "key": "phoenix_attack", "value": 4, "description": "+4 Phoenix attack"},
    {"name": "Hotter Breath", "key": "phoenix_fire", "value": 3, "description": "+3 Phoenix fire breath"},
    {"name": "Phoenix Ashes", "key": "phoenix_rebirth", "value": 10, "description": "+10% rebirth chance"},
    {"name": "Polished Shell", "key": "turtle_hp", "value": 10,
     "description": "+10 Turtle HP (and a fine monocle shine)"},
    {"name": "Battle Croak", "key": "frog_attack", "value": 3, "description": "+3 Mini Battle Frog attack"},
    {"name": "Lily Pad Armour", "key": "frog_hp", "value": 2, "description": "+2 Mini Battle Frog HP"},
    {"name": "Sharper Thorns", "key": "piranha_attack", "value": 5, "description": "+5 Piranha Plant attack"},
    {"name": "Thicker Stems", "key": "piranha_hp", "value": 3, "description": "+3 Piranha Plant HP"},
    {"name": "Oiled Gears", "key": "bear_attack", "value": 10,
     "description": "+10 Giant Mechanical Bear attack"},
    {"name": "Armour Plating", "key": "bear_hp", "value": 7, "description": "+7 Giant Mechanical Bear HP"},
]
GOBLIN_UPGRADES = [
    {"name": "Stronger Grog", "key": "goblin_attack", "value": 6,
     "description": "+6 Inebriated Goblin attack"},
    {"name": "Iron Helmets", "key": "goblin_hp", "value": 3,
     "description": "+3 Inebriated Goblin HP (dented, but helmets)"},
    {"name": "Spare Bones", "key": "skelly_hp", "value": 4, "description": "+4 Mr Skelly HP"},
    {"name": "Heavier Wheel", "key": "skelly_attack", "value": 5, "description": "+5 Mr Skelly wheel damage"},
    {"name": "Kondor Snacks", "key": "kondor_hp", "value": 10,
     "description": "+10 Bulbous Kondor HP (more bulbous)"},
    {"name": "Sharper Beak", "key": "kondor_bite", "value": 24,
     "description": "+24 Bulbous Kondor bite damage"},
    {"name": "Ruder Words", "key": "harpy_hp", "value": 5,
     "description": "+5 Harpy HP (thicker skin from all that shouting)"},
    {"name": "Angrier Bees", "key": "bees_attack", "value": 3, "description": "+3 Swarm of Bees attack"},
    {"name": "Bigger Hive", "key": "bees_hp", "value": 2, "description": "+2 Swarm of Bees HP"},
    {"name": "Rotor Blades", "key": "helicopter_attack", "value": 8, "description": "+8 Helicopter attack"},
    {"name": "Reinforced Hull", "key": "helicopter_hp", "value": 3, "description": "+3 Helicopter HP"},
    {"name": "Sharper Lance", "key": "horseman_attack", "value": 14,
     "description": "+14 Headless Horseman attack"},
    {"name": "Phantom Steed", "key": "horseman_hp", "value": 7, "description": "+7 Headless Horseman HP"},
]
TROOP_UPGRADES = {"pietr": PIETR_UPGRADES, "goblin_king": GOBLIN_UPGRADES}


def oasis_offer(hero_key, artefact_names):
    """What an oasis offers (take one): OASIS_CHOICES random troop upgrades of your hero,
    and the Lens of Truth if you don't have it yet."""
    picks = random.sample(TROOP_UPGRADES[hero_key], OASIS_CHOICES)
    if artefacts.LENS_OF_TRUTH["name"] not in artefact_names:
        picks.append(artefacts.LENS_OF_TRUTH)
    return picks


def take_upgrade(item, upgrades, log):
    """A free troop upgrade from an oasis."""
    upgrades[item["key"]] = upgrades.get(item["key"], 0) + item["value"]
    log.append(f"You take {item['name']} ({item['description']}).")


# every upgrade, for counting what you own
SHOP_ITEMS = HERO_ITEMS + PIETR_UPGRADES + GOBLIN_UPGRADES


def upgraded(unit_type, upgrades):
    """A copy of a unit type with your upgrades added: its own (e.g. gnome_attack), then the
    shop's percentages for all units (unit_atk_pct, unit_hp_pct)."""
    boosted = dict(unit_type)
    key = unit_type.get("base_key", unit_type.get("key", ""))  # variants share upgrades
    for stat in ("attack", "hp", "bite", "fire"):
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
    return BOSS_LOOT[boss_in_biome(level) - 1]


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
    """Shop items are one-time ("limit": 1, Bigger Camp 2); troop upgrades repeat."""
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
