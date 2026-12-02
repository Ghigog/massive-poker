"""Units and the fight between two armies.

No print() or input(): messages go into a `log` list, like rules.py.

Each army has a front row and a back row:
  - Front-row units hit the enemy front row. Once it's empty, they reach the back row,
    and once both rows are empty, the hero.
  - Back-row units hit the enemy back row first, then the front row,
    but they never hit the hero.
  - A unit with a favourite target ("prefers") goes for it first, in either row,
    and deals double damage to it.

Your army:                         The Goblin King's army:
  Gnome        x2 vs Goblins         Inebriated Goblin: cheap, sometimes too drunk to hit
  Elven Archer x2 vs the Kondor      Mr Skelly: rolls a wheel over your whole front row
  Phoenix      x2 vs Mr Skelly       Bulbous Kondor: a support, but while it lives
                                       - it throws a Goblin straight at your face
                                       - Mr Skelly's wheel rolls down its back, over your
                                         front row and into your back row, for big damage
                                       - every 4 rounds it bites your priciest unit
                                         (any row), or you if you have no units
"""
import random
from itertools import zip_longest

# ---------- Settings (placeholder numbers, tune later) ----------

REBIRTH_CHANCE = 30    # % chance a fallen Phoenix is reborn with half its hp
BONUS_MULTIPLIER = 2   # damage against the unit you're strong against
HERO_RETALIATION = 2   # hero fights back so units don't survive indefinitely
FOLD_DAMAGE = 2        # if you fold, you suffer a soft damage to units on your battlefield. stops permafolding if ahead.

DRUNK_MISS = 10        # % chance an Inebriated Goblin misses
THROW_MULTIPLIER = 3   # a thrown Goblin hits your hero for 3x its attack (and dies)
WHEEL_COMBO = 3        # the wheel rolled down a Kondor's back hits 3x harder

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
# Optional keys (a unit without them just doesn't have that trick):
#   ability: "rebirth" - may come back to life with half hp
#            "drunk"   - may miss its target
#            "wheel"   - hits every unit in a row (see the top of this file)
#            "support" - doesn't attack normally, makes the other units better
#   bite, bite_cooldown: a heavy attack on its own, slower timer (the Kondor)
#   prefers: the unit it attacks first, for double damage
#   essence: % chance to drop 1 essence when killed by your units (enemy units only)
PLAYER_UNITS = [
    {"name": "Gnome", "key": "gnome", "cost": 30, "attack": 3, "hp": 12, "cooldown": 1,
     "rows": ["front"], "prefers": "Inebriated Goblin"},
    {"name": "Elven Archer", "key": "archer", "cost": 70, "attack": 9, "hp": 12, "cooldown": 2,
     "rows": ["back"], "prefers": "Bulbous Kondor"},
    {"name": "Phoenix", "key": "phoenix", "cost": 140, "attack": 22, "hp": 35, "cooldown": 3,
     "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly"},
]

ENEMY_UNITS = [
    {"name": "Inebriated Goblin", "cost": 15, "attack": 3, "hp": 6, "cooldown": 1,
     "rows": ["front"], "ability": "drunk", "essence": 5},
    {"name": "Mr Skelly", "cost": 60, "attack": 3, "hp": 14, "cooldown": 3,
     "rows": ["back"], "ability": "wheel", "essence": 10},
    {"name": "Bulbous Kondor", "cost": 100, "attack": 0, "hp": 50, "cooldown": 2,
     "rows": ["front"], "ability": "support", "bite": 18, "bite_cooldown": 4, "essence": 15},
]
GOBLIN, SKELLY, KONDOR = ENEMY_UNITS

# One-line descriptions for the buy buttons
SPECIALS = {
    "Gnome": "front | x2 vs Goblins",
    "Elven Archer": "back | x2 vs Kondor",
    "Phoenix": "front or back | 30% rebirth, x2 vs Skelly",
    "Inebriated Goblin": f"front | {DRUNK_MISS}% miss",
    "Mr Skelly": "back | wheel hits your whole front row",
    "Bulbous Kondor": "front | throws Goblins at you, rolls the wheel "
                      "into your back row, bites 18 every 4 rnd",
}

# What each row means for a unit that can choose (shown in the placement popup)
ROW_HELP = {
    "front": "Front row: fights in the open and can hit the enemy hero.",
    "back": "Back row: safe until your front row falls, hits the enemy back row first, "
            "but never the enemy hero.",
}


class Unit:
    def __init__(self, unit_type, row=None):
        self.name = unit_type["name"]
        self.cost = unit_type["cost"]
        self.attack = unit_type["attack"]
        self.hp = unit_type["hp"]
        self.max_hp = unit_type["hp"]
        self.cooldown = unit_type["cooldown"]
        self.row = row or unit_type["rows"][0]  # "front" or "back"
        self.ability = unit_type.get("ability")  # .get gives None if the key is missing
        self.prefers = unit_type.get("prefers")
        self.rebirth = unit_type.get("rebirth", REBIRTH_CHANCE)  # shop upgrades can raise it
        self.essence = unit_type.get("essence", 0)  # % chance to drop essence
        self.charge = self.cooldown  # newly recruited units are ready immediately
        self.bite = unit_type.get("bite", 0)
        self.bite_cooldown = unit_type.get("bite_cooldown", 0)
        self.bite_charge = 0  # has to work up an appetite first


def buy_unit(unit_type, army, points, log, owner, row=None):
    if points < unit_type["cost"]:
        log.append("Not enough points.")
        return points
    unit = Unit(unit_type, row)
    army.append(unit)
    log.append(f"{owner} recruits a {unit.name} ({unit.row} row)!")
    return points - unit_type["cost"]


def row_of(army, row):
    return [unit for unit in army if unit.row == row]


def has_kondor(army):
    return any(unit.ability == "support" for unit in army)


# ---------- Fighting ----------

def turn_order(army, enemy_army, you_first=True):
    """Units take turns: your 1st, their 1st, your 2nd, their 2nd... (or theirs first).
    When one side runs out, the other side's remaining units go one after another."""
    first, second = (army, enemy_army) if you_first else (enemy_army, army)
    order = []
    for a, b in zip_longest(first, second):
        order += [unit for unit in (a, b) if unit is not None]
    return order


def fight_round(army, enemy_army, hp, boss_hp, log, you_first=True):
    """A whole fight in alternating turns (used by the sim; the GUI plays the turns
    one by one). Stops as soon as a hero drops. Returns (your hp, boss hp, essence)."""
    essence = 0
    for unit in turn_order(army, enemy_army, you_first):
        if hp <= 0 or boss_hp <= 0:
            break
        if unit in army:
            boss_hp, dropped = unit_turn(unit, army, enemy_army, boss_hp, "the Goblin King", log)
            essence += dropped
        elif unit in enemy_army:
            hp, _ = unit_turn(unit, enemy_army, army, hp, "you", log)
        # else: it died (or got thrown) before its turn
    return hp, boss_hp, essence


def unit_turn(unit, attackers, defenders, hero_hp, hero_name, log):
    """One unit's turn: charge up, and attack if charged.
    Returns (hero hp, essence dropped by defenders that died)."""
    essence = 0
    if unit.bite:
        hero_hp, essence = kondor_bite(unit, defenders, hero_hp, hero_name, log)
    unit.charge += 1
    if unit.charge < unit.cooldown:
        return hero_hp, essence
    unit.charge = 0

    if unit.ability == "support":
        hero_hp = kondor_throw(unit, attackers, hero_hp, hero_name, log)
    elif unit.ability == "wheel":
        essence += wheel_attack(unit, attackers, defenders, log)
    else:
        target = pick_target(unit, defenders)
        if target is not None:
            essence += hit(unit, target, unit.attack, defenders, log)
        elif unit.row == "front":  # back-row units never hit the hero
            hero_hp = hit_hero(unit, attackers, hero_hp, hero_name, log)
    return hero_hp, essence


def pick_target(unit, defenders):
    """Favourite target first (any row), then the row the unit can reach."""
    favourites = [d for d in defenders if d.name == unit.prefers]
    if favourites:
        return favourites[0]
    first, second = ("back", "front") if unit.row == "back" else ("front", "back")
    reachable = row_of(defenders, first) or row_of(defenders, second)
    return reachable[0] if reachable else None


def is_drunk_miss(unit, log):
    if unit.ability != "drunk":
        return False
    roll = random.randint(1, 100)
    if roll > DRUNK_MISS:
        return False
    log.append(f"{unit.name} hiccups and swings at thin air! (rolled {roll})")
    return True


def hit_hero(unit, army, hero_hp, hero_name, log):
    if is_drunk_miss(unit, log):
        return hero_hp
    hero_hp -= unit.attack
    log.append(f"{unit.name} hits {hero_name} for {unit.attack} damage!")
    unit.hp -= HERO_RETALIATION
    log.append(f"{hero_name} fights back for {HERO_RETALIATION} damage!")
    if unit.hp <= 0:
        log.append(f"{unit.name} has fallen!")
        army.remove(unit)
    return hero_hp


def kondor_throw(kondor, army, hero_hp, hero_name, log):
    """The Kondor hurls one Goblin over the battle, straight at the hero. Goodbye, Goblin."""
    goblins = [u for u in army if u.ability == "drunk"]
    if not goblins:
        return hero_hp
    goblin = goblins[0]
    damage = goblin.attack * THROW_MULTIPLIER
    army.remove(goblin)
    log.append(f"{kondor.name} throws an {goblin.name} at {hero_name} for {damage} damage! "
               f"The Goblin did not survive.")
    return hero_hp - damage


def kondor_bite(kondor, defenders, hero_hp, hero_name, log):
    """Every few rounds the Kondor bites the juiciest target: your priciest unit
    in any row, or you if you have no units. Returns (hero hp, essence dropped)."""
    kondor.bite_charge += 1
    if kondor.bite_charge < kondor.bite_cooldown:
        return hero_hp, 0
    kondor.bite_charge = 0
    if not defenders:
        log.append(f"{kondor.name} bites {hero_name} for {kondor.bite} damage! Chomp!")
        return hero_hp - kondor.bite, 0
    target = max(defenders, key=lambda unit: unit.cost)
    log.append(f"{kondor.name} lunges across the battlefield, jaws wide open!")
    return hero_hp, hit(kondor, target, kondor.bite, defenders, log)


def wheel_attack(skelly, army, defenders, log):
    """Hits every unit in the front row. With a Kondor around, the wheel rolls down its
    back, over the front row and into the back row, much harder."""
    damage = skelly.attack
    targets = row_of(defenders, "front") or row_of(defenders, "back")
    if has_kondor(army) and row_of(defenders, "back"):
        damage *= WHEEL_COMBO
        targets = row_of(defenders, "back")
        log.append(f"{skelly.name} rolls the wheel down the Kondor's back!")
    elif targets:
        log.append(f"{skelly.name} launches the wheel!")
    essence = 0
    for target in targets:
        essence += hit(skelly, target, damage, defenders, log)
    return essence


def hit(unit, target, damage, defenders, log):
    """One unit hits another. Returns 1 if the target died and dropped essence, else 0."""
    if is_drunk_miss(unit, log):
        return 0
    effective = ""
    if target.name == unit.prefers:
        damage *= BONUS_MULTIPLIER
        effective = " Super effective!"
    target.hp -= damage
    log.append(f"{unit.name} hits {target.name} for {damage} damage.{effective}")
    if target.hp > 0:
        return 0

    if target.ability == "rebirth":
        roll = random.randint(1, 100)
        if roll <= target.rebirth:
            target.hp = target.max_hp // 2
            log.append(f"{target.name} rises from the ashes with {target.hp} hp! "
                       f"(rolled {roll}, needed {target.rebirth} or less)")
            return 0
        log.append(f"{target.name} stays in the ashes. (rolled {roll})")
    log.append(f"{target.name} has fallen!")
    defenders.remove(target)
    return drop_essence(target, log)


def drop_essence(unit, log):
    """Only called when your units kill an enemy, so folds and retaliation never drop any."""
    if not unit.essence:
        return 0
    roll = random.randint(1, 100)
    if roll > unit.essence:
        return 0
    log.append(f"The {unit.name} drops 1 essence! (rolled {roll}, needed {unit.essence} or less)")
    return 1


def fold_penalty(army, log):
    for unit in list(army):
        unit.hp -= FOLD_DAMAGE
        log.append(f"{unit.name} suffers {FOLD_DAMAGE} damage while retreating.")
        if unit.hp <= 0:
            log.append(f"{unit.name} has fallen!")
            army.remove(unit)


# ---------- Enemy shopping ----------

def enemy_shopping(points, enemy_army, player_army, log):
    """Buy what the Goblin King wants most. Save up if it's nearly affordable."""
    while True:
        wish = enemy_wish(enemy_army, player_army)
        if points >= wish["cost"]:
            points = buy_unit(wish, enemy_army, points, log, "The Goblin King")
        elif points >= wish["cost"] // 2:
            log.append(f"The Goblin King is saving up for a {wish['name']}...")
            return points
        elif points >= GOBLIN["cost"]:
            points = buy_unit(GOBLIN, enemy_army, points, log, "The Goblin King")
        else:
            return points


def enemy_wish(enemy_army, player_army):
    names = [unit.name for unit in enemy_army]
    # A Kondor once there's an army for it to help
    if "Bulbous Kondor" not in names and len(enemy_army) >= 3:
        return KONDOR
    # About one Skelly for every 3 of your units
    if names.count("Mr Skelly") < max(1, len(player_army) // 3):
        return SKELLY
    return GOBLIN
