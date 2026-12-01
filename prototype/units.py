"""Units and the fight between two armies.

No print() or input(): messages go into a `log` list, like rules.py.

Rock-paper-scissors:
  Goblins swarm the Dragon     <->  the Dragon's breath burns groups of Goblins
  Knights crush Gnomes         <->  Trebuchets smash Knights
  Phoenixes dive on Trebuchets      (Gnomes are just cheap)
"""
import random

# ---------- Settings (placeholder numbers, tune later) ----------

SWARM_BONUS = 0.10     # each extra Goblin adds +15% damage to every Goblin...
SWARM_MAX = 1.0        # ...up to +100% (reached at 10 Goblins)
AOE_TARGETS = 3        # the Dragon's breath hits this many units
REBIRTH_CHANCE = 30    # % chance a fallen Phoenix is reborn with half its hp
BONUS_MULTIPLIER = 2   # damage against the unit you're strong against
HERO_RETALIATION = 2   # hero fights back so units don't survive indefinitely
FOLD_DAMAGE = 2        # if you fold, you suffer a soft damage to units on your battlefield. stops permafolding if ahead.

# Optional keys (a unit without them just doesn't have that trick):
#   ability: "swarm"   - stronger the more Goblins are in the army
#            "aoe"     - hits several units at once
#            "rebirth" - may come back to life with half hp
#   prefers: the unit it attacks first
#   bonus:   True if it also deals double damage to the unit it prefers
#   dodge:   % chance to dodge each hit
PLAYER_UNITS = [
    {"name": "Goblin", "cost": 25, "attack": 3, "hp": 6, "cooldown": 1,
     "ability": "swarm", "prefers": "Dragon"},
    {"name": "Knight", "cost": 75, "attack": 8, "hp": 22, "cooldown": 2,
     "prefers": "Gnome", "bonus": True},
    {"name": "Phoenix", "cost": 225, "attack": 30, "hp": 40, "cooldown": 3,
     "ability": "rebirth", "prefers": "Trebuchet", "bonus": True},
]

ENEMY_UNITS = [
    {"name": "Gnome", "cost": 20, "attack": 3, "hp": 5, "cooldown": 1},
    {"name": "Trebuchet", "cost": 70, "attack": 7, "hp": 18, "cooldown": 3,
     "dodge": 40, "prefers": "Knight", "bonus": True},
    {"name": "Dragon", "cost": 250, "attack": 12, "hp": 60, "cooldown": 3,
     "ability": "aoe", "prefers": "Goblin"},
]

# One-line descriptions for the buy buttons
SPECIALS = {
    "Goblin": "swarm: +15% per Goblin (max +100%)",
    "Knight": "x2 vs Gnomes",
    "Phoenix": "50% rebirth, x2 vs Trebuchets",
    "Gnome": "cheap",
    "Trebuchet": "40% dodge, x2 vs Knights",
    "Dragon": "breath hits 3, hunts Goblins",
}


class Unit:
    def __init__(self, unit_type):
        self.name = unit_type["name"]
        self.cost = unit_type["cost"]
        self.attack = unit_type["attack"]
        self.hp = unit_type["hp"]
        self.max_hp = unit_type["hp"]
        self.cooldown = unit_type["cooldown"]
        self.ability = unit_type.get("ability")  # .get gives None if the key is missing
        self.prefers = unit_type.get("prefers")
        self.bonus = unit_type.get("bonus", False)
        self.dodge = unit_type.get("dodge", 0)
        self.charge = self.cooldown  # newly recruited units are ready immediately


def buy_unit(unit_type, army, points, log, owner):
    if points < unit_type["cost"]:
        log.append("Not enough points.")
        return points
    army.append(Unit(unit_type))
    log.append(f"{owner} recruits a {unit_type['name']}!")
    return points - unit_type["cost"]


# ---------- Fighting ----------

def army_attack(attackers, defenders, hero_hp, hero_name, log,
                points=0, pay_each_attack=False):
    """Every charged attacker strikes. If no defenders are left, the hero gets hit."""
    for unit in  list(attackers):
        unit.charge += 1
        if unit.charge < unit.cooldown:
            continue
        if pay_each_attack:
            if points < unit.cost:
                log.append(f"{unit.name} is ready but you can't pay {unit.cost}.")
                continue
            points -= unit.cost
        unit.charge = 0

        targets = pick_targets(unit, defenders)
        if not targets:
            damage = attack_damage(unit, None, attackers)
            hero_hp -= damage
            log.append(f"{unit.name} hits {hero_name} for {damage} damage!")
            unit.hp -= HERO_RETALIATION
            log.append(f"{hero_name} fights back for {HERO_RETALIATION} damage!")
        if unit.hp <= 0:
            log.append(f"{unit.name} has fallen!")
            attackers.remove(unit)
        for target in targets:
            hit(unit, target, attackers, defenders, log)
    return hero_hp, points


def pick_targets(unit, defenders):
    """Favourite targets first, then whoever is at the front of the line."""
    favourites = [d for d in defenders if d.name == unit.prefers]
    others = [d for d in defenders if d.name != unit.prefers]
    count = AOE_TARGETS if unit.ability == "aoe" else 1
    return (favourites + others)[:count]


def attack_damage(unit, target, army):
    damage = unit.attack
    if unit.ability == "swarm":
        swarm_size = sum(1 for u in army if u.ability == "swarm")
        damage *= 1 + min(SWARM_BONUS * (swarm_size - 1), SWARM_MAX)
    if target is not None and unit.bonus and target.name == unit.prefers:
        damage *= BONUS_MULTIPLIER
    return round(damage)


def hit(unit, target, army, defenders, log):
    if target.dodge:
        roll = random.randint(1, 100)
        if roll <= target.dodge:
            log.append(f"{target.name} dodges the {unit.name}! "
                       f"(rolled {roll}, dodges on {target.dodge} or less)")
            return

    damage = attack_damage(unit, target, army)
    target.hp -= damage
    effective = " Super effective!" if unit.bonus and target.name == unit.prefers else ""
    log.append(f"{unit.name} hits {target.name} for {damage} damage.{effective}")
    if target.hp > 0:
        return

    if target.ability == "rebirth":
        roll = random.randint(1, 100)
        if roll <= REBIRTH_CHANCE:
            target.hp = target.max_hp // 2
            log.append(f"{target.name} rises from the ashes with {target.hp} hp! "
                       f"(rolled {roll}, needed {REBIRTH_CHANCE} or less)")
            return
        log.append(f"{target.name} stays in the ashes. (rolled {roll})")
    log.append(f"{target.name} has fallen!")
    defenders.remove(target)

def fold_penalty(army, log):
    for unit in list(army):
        unit.hp -= FOLD_DAMAGE
        log.append(f"{unit.name} suffers {FOLD_DAMAGE} damage while retreating.")
        if unit.hp <= 0:
            log.append(f"{unit.name} has fallen!")
            army.remove(unit)

# ---------- Enemy shopping ----------

def enemy_shopping(points, enemy_army, player_army, log):
    """Buy the counter to the player's army. Save up if it's nearly affordable."""
    gnome = ENEMY_UNITS[0]
    while True:
        wish = enemy_wish(points, player_army)
        if points >= wish["cost"]:
            points = buy_unit(wish, enemy_army, points, log, "The enemy")
        elif points >= wish["cost"] // 2:
            log.append(f"The enemy is saving up for a {wish['name']}...")
            return points
        elif points >= gnome["cost"]:
            points = buy_unit(gnome, enemy_army, points, log, "The enemy")
        else:
            return points


def enemy_wish(points, player_army):
    names = [unit.name for unit in player_army]
    if names.count("Goblin") >= 3 or "Phoenix" in names:
        return ENEMY_UNITS[2]  # Dragon
    if "Knight" in names:
        return ENEMY_UNITS[1]  # Trebuchet
    for unit_type in reversed(ENEMY_UNITS):  # nothing to counter: best it can afford
        if points >= unit_type["cost"]:
            return unit_type
    return ENEMY_UNITS[0]
