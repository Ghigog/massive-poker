"""Units and the fight between two armies.

No print() or input(): messages go into a `log` list, like rules.py.

Targeting: every unit (archers included) can attack any enemy unit, in either row, or the
enemy hero, EXCEPT while the enemy has a unit with Taunt (the tanks, and the Protective
Wall): then it must attack a Taunt unit first. Rows still matter for the wheel (it rolls
over the front row) and for where units stand. A unit with a favourite target ("prefers")
deals double damage to it.

There are two heroes (HEROES at the bottom). You play one, the other is the boss.

Pietr's army:                      The Goblin King's army:
  Gnome: cheap front line            Inebriated Goblin: cheap, sometimes too drunk to hit
  Elven Archer x2 vs the Kondor      Mr Skelly: rolls a wheel over your whole front row
  Phoenix      x2 vs Mr Skelly       Harpy: insults a Gnome or Archer and pecks
  Turtle: a tank whose                it: it takes double damage for a while
    shell blocks the wheel once      Bulbous Kondor: a support, but while it lives
                                       - it throws a Goblin straight at your face
                                       - Mr Skelly's wheel rolls down its back, over your
                                         front row and into your back row, for big damage
                                       - every 4 rounds it bites your priciest unit
                                         (any row), or you if you have no units
More troops (plain stats for now):
  Mini Battle Frog (cheap)             Swarm of Bees (cheap)
  Piranha Plant (medium)              Helicopter (medium, back row)
  Giant Mechanical Bear (expensive)    Headless Horseman (expensive)
Every troop also has two variants (other colours, slightly different stats).
"""
import random

# ---------- Settings (placeholder numbers, tune later) ----------

REBIRTH_CHANCE = 30    # % chance a fallen Phoenix is reborn with half its hp
BONUS_MULTIPLIER = 2   # damage against the unit you're strong against
HERO_RETALIATION = 2   # hero fights back so units don't survive indefinitely
FOLD_DAMAGE = 10       # every troop of the folder takes this: stops permafolding when ahead (bet_sim.py)

DRUNK_MISS = 10        # % chance an Inebriated Goblin misses
# Drinking (part B #7): before a fight a side may make its Goblins drink (drink): for that
# fight they deal DRINK_BONUS % more damage but miss DRINK_MISS % of the time. A Goblin the
# Kondor throws gets the bonus and never misses. The AI drinks when it's losing (ai_drinks).
DRINK_BONUS = 50
DRINK_MISS = 30
THROW_MULTIPLIER = 3   # a thrown Goblin hits your hero for 3x its attack (and dies)
WHEEL_COMBO = 150      # % damage when the wheel rolls down a Kondor's back (was 2x, before
                       # that 3x: too strong once armies got big)
WHEEL_TARGETS = 3      # the wheel hits at most this many troops of the row (part B #8: it
                       # hit the whole row, up to 6)
WEAKENED_MULTIPLIER = 2  # an insulted (weakened) unit takes double damage...
WEAKENED_FIGHTS = 2      # ...for the rest of this fight and the next 2
LOOT_CHIPS = 25         # chips a unit drops when your units kill it (chance: "loot")
INSULT_TARGETS = ("Gnome", "Elven Archer")  # who the Harpy's insults hurt
# Poison (the Bees): every hit adds 1 poison to the target, unit or hero, and sets it to
# last POISON_TURNS more ticks. A poisoned unit takes its poison as damage at the start of
# each of its turns; a poisoned hero at the end of each fight. After POISON_TURNS ticks
# without a new sting it wears off. The Frog cures its whole side (hero included) every
# CURE_EVERY turns of its own, and still attacks.
# The troop cap: at most MAX_TROOPS units per side on the field (the Protective Wall doesn't
# count). Playing a troop card when your field is full reinforces one of your troops
# instead: it heals to full, or if it's unhurt it gains FORTIFY % max HP. Dead troops are
# gone; to field another you need another card.
JUICE_BONUS = 50       # % more damage for berserk melee troops (Jungle Juice)
MAX_TROOPS = 6
FORTIFY = 25
POISON_TURNS = 3
CURE_EVERY = 3
FIRE_COOLDOWN = 3      # a back-row Phoenix breathes fire every this many fights (part B #6)

# The Protective Wall (the effect card of that name, effects.py): a 20 HP wall with Taunt
# (it must be attacked first). It doesn't attack, doesn't count toward MAX_TROOPS and
# crumbles at the end of the fight. One at a time.
PROTECTIVE_WALL = {"name": "Protective Wall", "role": "tank", "key": "wall", "cost": 0,
                   "attack": 0, "hp": 20, "cooldown": 1, "rows": ["front"], "ability": "wall",
                   "taunt": True}

# Where units stand in a row, from the middle of the field outwards ("cheap melee": melee
# units costing less than CHEAP_MELEE, the super frontliners). Units nearer the middle
# are also hit first.
CHEAP_MELEE = 50
BANDS = {"front": ["cheap melee", "melee", "tank", "support", "ranged"],
         "back": ["ranged", "support", "cheap melee", "melee", "tank"]}

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
# Optional keys (a unit without them just doesn't have that trick):
#   ability: "rebirth" - may come back to life with half hp
#            "drunk"   - may miss its target
#            "wheel"   - hits every unit in a row (see the top of this file)
#            "support" - doesn't attack normally, makes the other units better
#            "shell"   - the first wheel hit does nothing, but cracks the shell
#            "insult"  - weakens every Gnome and Archer, then hits one (else the nearest troop)
#            "poison"  - every hit poisons the target, unit or hero (see CURE_EVERY)
#            "cure"    - every CURE_EVERY turns, clears the poison of its side and hero
#   bite, bite_cooldown: a heavy attack on its own, slower timer (the Kondor)
#   prefers: the unit it attacks first, for double damage
#   loot: % chance to drop LOOT_CHIPS chips when killed by the player's units

# role: "support", "melee", "ranged" or "tank": sets the turn order and where the unit
#       stands in its row (see formation)
# Pietr's troops. Every troop (and its variants) is a card in the hero's collection; both
# sides build a deck of 20 or more cards from it (deck.py).
PIETR_UNITS = [
    {"name": "Gnome", "role": "melee", "key": "gnome", "cost": 25, "attack": 10, "hp": 17, "cooldown": 1,
     "rows": ["front"], "loot": 5},
    {"name": "Elven Archer", "role": "ranged", "key": "archer", "cost": 70, "attack": 30, "hp": 22, "cooldown": 2,
     "rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10},
    # Phoenix (part B #6): in the front row it attacks every fight; in the back row it breathes
    # fire instead, every FIRE_COOLDOWN fights: "fire" damage to every enemy troop (ignores
    # Taunt; x2 vs Mr Skelly). ATK was 132 every 3 fights; fire is 25% of that.
    {"name": "Phoenix", "role": "melee", "key": "phoenix", "cost": 100, "attack": 24, "hp": 42, "cooldown": 1,
     "fire": 18,
     "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15},
    {"name": "Turtle", "role": "tank", "key": "turtle", "cost": 50, "attack": 10, "hp": 48, "cooldown": 1,
     "rows": ["front"], "ability": "shell", "loot": 10, "taunt": True},
    # Newer troops: plain stats for now (tricks later). Tuned with python sim.py cards:
    # each is about as good as 2 more of the starting card of the same price (boss 2-3).
    {"name": "Mini Battle Frog", "role": "melee", "key": "frog", "cost": 30, "attack": 13, "hp": 14, "cooldown": 1,
     "rows": ["front"], "ability": "cure", "loot": 5},
    {"name": "Piranha Plant", "role": "melee", "key": "piranha", "cost": 60, "attack": 26, "hp": 36, "cooldown": 2,
     "rows": ["front"], "loot": 10},  # in the back row it was too weak (sim)
    {"name": "Giant Mechanical Bear", "role": "tank", "key": "bear", "cost": 130, "attack": 56, "hp": 84,
     "cooldown": 2, "rows": ["front"], "loot": 15, "taunt": True},
]
GNOME, ARCHER, PHOENIX, TURTLE, FROG, PIRANHA, BEAR = PIETR_UNITS

# The Goblin King's troops
GOBLIN_UNITS = [
    {"name": "Inebriated Goblin", "role": "melee", "key": "goblin", "cost": 20, "attack": 13, "hp": 12, "cooldown": 1,
     "rows": ["front"], "ability": "drunk", "loot": 5},
    {"name": "Mr Skelly", "role": "ranged", "key": "skelly", "cost": 60, "attack": 8, "hp": 22, "cooldown": 3,
     "rows": ["back"], "ability": "wheel", "loot": 10},
    {"name": "Bulbous Kondor", "role": "tank", "key": "kondor", "cost": 100, "attack": 0, "hp": 78, "cooldown": 2,
     "rows": ["front"], "ability": "support", "bite": 60, "bite_cooldown": 4, "loot": 15, "taunt": True},
    {"name": "Harpy", "role": "support", "key": "harpy", "cost": 40, "attack": 10, "hp": 16, "cooldown": 2,
     "rows": ["back"], "ability": "insult", "loot": 10},
    # Newer troops: plain stats for now. Tuned with python sim.py cards. Cheap cards
    # that are too weak make your draws worse (3/9 Bees did), so they hit a bit harder.
    {"name": "Swarm of Bees", "role": "melee", "key": "bees", "cost": 25, "attack": 13, "hp": 14, "cooldown": 1,
     "rows": ["front"], "ability": "poison", "loot": 5},
    {"name": "Helicopter", "role": "ranged", "key": "helicopter", "cost": 70, "attack": 33, "hp": 31, "cooldown": 2,
     "rows": ["back"], "loot": 10},
    {"name": "Headless Horseman", "role": "melee", "key": "horseman", "cost": 130, "attack": 60, "hp": 88,
     "cooldown": 2, "rows": ["front"], "loot": 15},
]
GOBLIN, SKELLY, KONDOR, HARPY, BEES, HELICOPTER, HORSEMAN = GOBLIN_UNITS


# Variants: every troop has two more cards, the same troop in another colour with slightly
# different stats (same ability, rows, cooldown, favourite target and price). Each hero has
# 7 troops + 14 variants = 21 troop cards. A variant counts as its base troop wherever a
# troop is named (favourite targets, Harpy insults, the AI's wishes: see `family`) and
# shares the base troop's shop upgrades and sounds (base_key).
#   hue: how far the drawing's colours are turned round the colour wheel (0-1)
def variant(base, name, key, hue, **stats):
    card = dict(base)
    card.update(name=name, key=key, base=base["name"], base_key=base["key"], hue=hue)
    card.update(stats)
    return card


PIETR_VARIANTS = [
    variant(GNOME, "Gnome Brawler", "gnome_brawler", 0.35, attack=13, hp=13),
    variant(ARCHER, "Elven Longbow", "longbow", 0.55, attack=36, hp=18),
    variant(PHOENIX, "Frost Phoenix", "frost_phoenix", 0.55, attack=20, hp=50, fire=15),
    variant(TURTLE, "Snapping Turtle", "snapping_turtle", 0.75, attack=16, hp=41),
    variant(FROG, "Mini Battle Toad", "toad", 0.6, attack=10, hp=18),
    variant(PIRANHA, "Venus Flytrap", "flytrap", 0.4, attack=33, hp=30),
    variant(BEAR, "Giant Mechanical Panda", "panda", 0.5, attack=46, hp=96),
]
GOBLIN_VARIANTS = [
    variant(GOBLIN, "Hungover Goblin", "hungover_goblin", 0.6, attack=10, hp=16),
    variant(SKELLY, "Mrs Skelly", "mrs_skelly", 0.8, attack=10, hp=19),
    variant(KONDOR, "Bald Kondor", "bald_kondor", 0.5, hp=66, bite=73),
    variant(HARPY, "Shrieking Harpy", "shrieking_harpy", 0.4, attack=7, hp=20),
    variant(BEES, "Swarm of Wasps", "wasps", 0.9, attack=17, hp=11),
    variant(HELICOPTER, "Gyrocopter", "gyrocopter", 0.5, attack=26, hp=38),
    variant(HORSEMAN, "Headless Horsewoman", "horsewoman", 0.75, attack=70, hp=74),
]
# Part B #10: all troop numbers were retuned: ATK (bite, fire) x0.5 and HP x1.2, so an average
# troop survives 2-3 fights (sim: python sim.py stats); the Goblin King's troops ATK x0.85 more
# (his pairs passive made him the stronger hero); part B #11: Pietr's troops ATK x1.1 (run sim).
# Variants 3 and 4 (part B #2): slightly stronger than the base troop and the first variant,
# and LOCKED: each run starts without them, and after each boss you may unlock one of two
# offered (deck.unlock_offer, for deck.unlock_price chips). Their names shine blue.
# tier: 3 or 4 (deck.is_locked_tier). V3 keeps its old shape (mostly more HP) x1.1; V4 is the
# base troop x1.12.
def locked(card, tier):
    card["tier"] = tier
    return card


PIETR_VARIANTS_3 = [
    locked(variant(GNOME, "Gnome Shieldbearer", "shieldbearer", 0.7, attack=8, hp=25), 3),
    locked(variant(ARCHER, "Elven Scout", "elven_scout", 0.2, attack=28, hp=29), 3),
    locked(variant(PHOENIX, "Ember Phoenix", "ember_phoenix", 0.85, attack=31, hp=40, fire=24), 3),
    locked(variant(TURTLE, "Giant Tortoise", "tortoise", 0.3, attack=9, hp=68), 3),
    locked(variant(FROG, "Tree Frog", "tree_frog", 0.2, attack=18, hp=13), 3),
    locked(variant(PIRANHA, "Strangler Vine", "strangler_vine", 0.8, attack=24, hp=48), 3),
    locked(variant(BEAR, "Clockwork Polar Bear", "polar_bear", 0.2, attack=73, hp=79), 3),
]
PIETR_VARIANTS_4 = [
    locked(variant(GNOME, "Gnome Veteran", "gnome_veteran", 0.12, attack=11, hp=19), 4),
    locked(variant(ARCHER, "Elven Ranger", "elven_ranger", 0.85, attack=33, hp=24), 4),
    locked(variant(PHOENIX, "Golden Phoenix", "golden_phoenix", 0.15, attack=26, hp=47, fire=20), 4),
    locked(variant(TURTLE, "Iron Turtle", "iron_turtle", 0.6, attack=11, hp=54), 4),
    locked(variant(FROG, "Royal Battle Frog", "royal_frog", 0.9, attack=15, hp=16), 4),
    locked(variant(PIRANHA, "King Piranha", "king_piranha", 0.65, attack=30, hp=41), 4),
    locked(variant(BEAR, "Steam Bear", "steam_bear", 0.08, attack=63, hp=94), 4),
]
GOBLIN_VARIANTS_3 = [
    locked(variant(GOBLIN, "Rowdy Goblin", "rowdy_goblin", 0.25, attack=18, hp=11), 3),
    locked(variant(SKELLY, "Skelly Jr", "skelly_jr", 0.3, attack=7, hp=31), 3),
    locked(variant(KONDOR, "Plump Kondor", "plump_kondor", 0.15, hp=103, bite=54), 3),
    locked(variant(HARPY, "Old Harpy", "old_harpy", 0.75, attack=14, hp=13), 3),
    locked(variant(BEES, "Swarm of Hornets", "hornets", 0.5, attack=12, hp=19), 3),
    locked(variant(HELICOPTER, "War Blimp", "war_blimp", 0.2, attack=24, hp=50), 3),
    locked(variant(HORSEMAN, "Headless Knight", "headless_knight", 0.3, attack=56, hp=113), 3),
]
GOBLIN_VARIANTS_4 = [
    locked(variant(GOBLIN, "Sozzled Goblin", "sozzled_goblin", 0.45, attack=15, hp=13), 4),
    locked(variant(SKELLY, "Sir Skelly", "sir_skelly", 0.6, attack=8, hp=24), 4),
    locked(variant(KONDOR, "Royal Kondor", "royal_kondor", 0.7, hp=88, bite=67), 4),
    locked(variant(HARPY, "Harpy Queen", "harpy_queen", 0.2, attack=11, hp=18), 4),
    locked(variant(BEES, "Killer Bees", "killer_bees", 0.15, attack=15, hp=16), 4),
    locked(variant(HELICOPTER, "Battle Copter", "battle_copter", 0.85, attack=37, hp=35), 4),
    locked(variant(HORSEMAN, "Headless Duke", "headless_duke", 0.6, attack=67, hp=98), 4),
]
PIETR_UNITS += PIETR_VARIANTS + PIETR_VARIANTS_3 + PIETR_VARIANTS_4
GOBLIN_UNITS += GOBLIN_VARIANTS + GOBLIN_VARIANTS_3 + GOBLIN_VARIANTS_4


def family(unit):
    """The troop a unit (or unit type) is a variant of, or its own name: "Gnome" for a
    Gnome Brawler. Favourite targets, insults and the AI's wishes go by family."""
    if isinstance(unit, dict):
        return unit.get("base", unit["name"])
    return unit.family


# What each row means for a unit that can choose (shown in the placement popup)
ROW_HELP = {
    "front": "Front row: in the way of Mr Skelly's wheel.",
    "back": "Back row: safe from the wheel (unless a Kondor rolls it down its back).",
}


class Unit:
    def __init__(self, unit_type, row=None):
        self.name = unit_type["name"]
        self.family = unit_type.get("base", self.name)  # a variant counts as its base troop
        self.cost = unit_type["cost"]
        self.attack = unit_type["attack"]
        self.hp = unit_type["hp"]
        self.max_hp = unit_type["hp"]
        self.cooldown = unit_type["cooldown"]
        self.row = row or unit_type["rows"][0]  # "front" or "back"
        self.rows = list(unit_type["rows"])  # the rows it may stand in (move_row)
        self.ability = unit_type.get("ability")  # .get gives None if the key is missing
        self.prefers = unit_type.get("prefers")
        self.rebirth = unit_type.get("rebirth", REBIRTH_CHANCE)  # shop upgrades can raise it
        self.loot = unit_type.get("loot", 0)  # % chance to drop chips when killed
        self.fire = unit_type.get("fire", 0)  # the Phoenix's fire breath (back row)
        self.charge = max(self.cooldown, FIRE_COOLDOWN if self.fire else 0)  # ready at once
        self.bite = unit_type.get("bite", 0)
        self.bite_cooldown = unit_type.get("bite_cooldown", 0)
        self.bite_charge = 0  # has to work up an appetite first
        self.shell = self.ability == "shell"  # the Turtle's shell, until the wheel cracks it
        self.weakened = 0     # fights left of taking double damage (Harpy insults)
        self.role = unit_type.get("role", "melee")
        self.acted = False    # had its turn in this fight (others prefer to hit those)
        self.taunt = unit_type.get("taunt", False)  # enemies must attack it first
        self.poison = 0       # damage it takes at the start of each of its turns (Bees)
        self.poison_turns = 0  # ticks left before the poison wears off
        self.fortified = 0     # times a card fortified it (+FORTIFY % max HP each)
        self.stunned = False   # Storm: sits out the next fight
        self.berserk = False   # Jungle Juice: melee deals JUICE_BONUS % more next fight
        self.turns = 0        # turns it has had (the Frog cures every CURE_EVERY)
        self.barrier = False  # Pietr's passive: blocks all damage for the next fight
        self.drinking = False  # a Goblin made to drink: more damage, more misses (this fight)





def troop_count(army):
    """Troops on the field, for the cap (a Protective Wall doesn't count)."""
    return sum(1 for unit in army if unit.ability != "wall")


def field_full(army, cap=MAX_TROOPS):
    """cap: this side's troop cap (MAX_TROOPS + Bigger Camp, shop.py; the boss: its bonuses)."""
    return troop_count(army) >= cap


def buy_unit(unit_type, army, mana, log, owner, row=None, cap=MAX_TROOPS):
    if mana < unit_type["cost"]:
        log.append("Not enough mana.")
        return mana
    if field_full(army, cap):
        log.append(f"The field is full ({cap} troops): reinforce a troop instead.")
        return mana
    unit = Unit(unit_type, row)
    army.append(unit)
    log.append(f"{owner} recruits a {unit.name} ({unit.row} row)!")
    return mana - unit_type["cost"]


# Before the fight (playtest round 2, #3): a troop summoned since the last fight can still be
# taken back (full refund; the caller puts its card back in the hand: deck.take_back) or, if
# it can stand in either row (the Phoenix), moved to the other row. Once the fight starts it
# stays. The game keeps track of which troops are new.

def take_back(unit, army, mana, log, owner):
    """A troop summoned since the last fight leaves the field. Returns mana (refunded)."""
    army.remove(unit)
    log.append(f"{owner} takes back the {unit.name}: +{unit.cost} mana.")
    return mana + unit.cost


def move_row(unit, log, owner):
    """Moves a troop that can stand in either row to the other one. Returns True if it moved."""
    others = [row for row in unit.rows if row != unit.row]
    if not others:
        return False
    unit.row = others[0]
    log.append(f"{owner} moves the {unit.name} to the {unit.row} row.")
    return True


def reinforce_preview(unit):
    """What reinforcing this troop would do, before it's done: ("heal", hp now, hp after)
    if it's hurt, else ("fortify", max HP now, max HP after)."""
    if unit.hp < unit.max_hp:
        return "heal", unit.hp, unit.max_hp
    return "fortify", unit.max_hp, unit.max_hp + max(1, unit.max_hp * FORTIFY // 100)


def reinforce(unit, card, mana, log, owner):
    """Play a troop card on one of your troops (the field is full): it heals to full, or
    if it's unhurt it gains FORTIFY % max HP. Costs the card's price. Returns mana left."""
    if mana < card["cost"]:
        log.append("Not enough mana.")
        return mana
    kind, before, after = reinforce_preview(unit)
    if kind == "heal":
        log.append(f"{owner} heals {unit.name} to full HP ({unit.max_hp}).")
        unit.hp = unit.max_hp
    else:
        gain = after - before
        unit.max_hp += gain
        unit.hp += gain
        unit.fortified += 1
        log.append(f"{owner} fortifies {unit.name}: +{gain} max HP ({unit.max_hp}).")
    return mana - card["cost"]


def ai_reinforce(mana, cards, army, log, owner, fortify=True):
    """The AI reinforces one troop with its cheapest affordable card: the most hurt one,
    or (if nobody is hurt and fortify is allowed) its priciest. Returns (mana, card used
    or None)."""
    affordable = sorted((c for c in cards if c["cost"] <= mana), key=lambda c: c["cost"])
    troops = [u for u in army if u.ability != "wall"]
    if not affordable or not troops:
        return mana, None
    hurt = [u for u in troops if u.hp < u.max_hp]
    if hurt:
        unit = min(hurt, key=lambda u: u.hp / u.max_hp)
    elif fortify:
        unit = max(troops, key=lambda u: u.cost)
    else:
        return mana, None
    return reinforce(unit, affordable[0], mana, log, owner), affordable[0]


def row_of(army, row):
    return [unit for unit in army if unit.row == row]


def band(unit):
    """The unit's place in its row: cheap melee units are the super frontliners."""
    if unit.role == "melee" and unit.cost < CHEAP_MELEE:
        return "cheap melee"
    return unit.role


def formation(army, row):
    """The units of a row from the middle of the field outwards: by band, then in the
    order they were bought. Attackers hit the front of the formation first."""
    return sorted(row_of(army, row), key=lambda unit: BANDS[row].index(band(unit)))


def has_kondor(army):
    return any(unit.ability == "support" for unit in army)


# ---------- Fighting ----------
# A fight is a series of group attacks, the sides taking turns: pick one of your troop
# types, then its target, and every ready unit of that type attacks it, one after another.
# Units that weren't needed (the target already fell) stay ready for a later turn. Troop
# types with an area or automatic attack (the wheel, the Kondor, the Harpy) need no
# target. The fight ends when every unit has acted. The AI picks with ai_choice.

HERO = "hero"  # a target: the enemy hero


def raise_wall(army, log, whose):
    """A Protective Wall (Taunt, 20 HP) for the next fight. Returns False if the side
    already has one (one at a time). whose: "your" or "the Goblin King's", for the log."""
    if any(unit.ability == "wall" for unit in army):
        log.append("There's already a Protective Wall.")
        return False
    army.append(Unit(PROTECTIVE_WALL))
    log.append(f"A Protective Wall rises in front of {whose} troops!")
    return True


def end_of_fight(*armies, log=None):
    """After every fight: insults wear off a little, Storm and Jungle Juice wear off, and
    Protective Walls crumble."""
    for army in armies:
        for unit in list(army):
            unit.weakened = max(0, unit.weakened - 1)
            unit.stunned = unit.berserk = unit.barrier = unit.drinking = False
            if unit.ability == "wall":
                army.remove(unit)
                if log is not None:
                    log.append("The Protective Wall crumbles.")


def new_poison(you_mushroom=False, enemy_mushroom=False):
    """The heroes' state in fights, kept across the fights of a boss: their poison ("you":
    damage per fight, "enemy": ..., "you_turns": fights left before it wears off,
    "enemy_turns": ...) and the Magic Mushroom ("you_mushroom", "enemy_mushroom": it blocks
    the next attack on that hero, once per boss; shop.py)."""
    return {"you": 0, "enemy": 0, "you_turns": 0, "enemy_turns": 0,
            "you_mushroom": you_mushroom, "enemy_mushroom": enemy_mushroom}


def mushroom_blocks(poison, hero_side, attacker, log):
    """The Magic Mushroom: blocks this attack on the hero of hero_side, then it's gone."""
    if poison is None or not poison.get(hero_side + "_mushroom"):
        return False
    poison[hero_side + "_mushroom"] = False
    log.append(f"A Magic Mushroom pops up and blocks the {attacker}'s attack!")
    return True


def poison_tick(amount, turns):
    """One poison tick: (damage now, poison left, ticks left). It wears off after its
    last tick."""
    turns -= 1
    return amount, (amount if turns > 0 else 0), max(turns, 0)


def begin_fight(army, enemy_army, poison, log):
    """Start of a fight: nobody has acted yet. Units still charging up (cooldown) just
    charge: their turn is used up, they can't be picked this fight."""
    for side, units in (("you", army), ("enemy", enemy_army)):
        for unit in list(units):
            unit.acted = unit.ability == "wall" or unit.stunned  # a wall never acts
            if unit.stunned:
                log.append(f"{unit.name} is blown off course by the storm and sits this fight out.")
            if not unit.acted and not unit.bite and unit.charge + 1 < attack_cooldown(unit):
                unit_turn(unit, units, [], 0, "", log, poison, side)


def fights_until_attack(unit):
    """Between fights: in how many fights the unit attacks (1 = the next one). Units still
    charging (cooldown) sit the coming fights out (begin_fight)."""
    return max(1, attack_cooldown(unit) - unit.charge)


def attack_cooldown(unit):
    """Fights between two attacks: the cooldown, or for a back-row Phoenix its fire breath."""
    return FIRE_COOLDOWN if breathes_fire(unit) else unit.cooldown


def breathes_fire(unit):
    """A Phoenix in the back row breathes fire instead of attacking (part B #6)."""
    return unit.fire > 0 and unit.row == "back"


def ready_groups(army):
    """The troop types that can still act this fight: {name: [ready units]}, in buy order."""
    groups = {}
    for unit in army:
        if not unit.acted:
            groups.setdefault(unit.name, []).append(unit)
    return groups


def needs_target(unit):
    """Area and automatic attacks (wheel, fire, Kondor, Harpy) need no target."""
    return unit.ability not in ("wheel", "support", "insult") and not breathes_fire(unit)


def taunters(defenders):
    """The enemy units with Taunt: while any lives, attacks must go to them."""
    return [d for d in defenders if d.taunt]


def targets(unit, defenders):
    """Who a unit may attack: any enemy unit in either row, or the enemy hero (HERO).
    While the enemy has Taunt units (tanks, the Protective Wall), only those."""
    return taunters(defenders) or list(defenders) + [HERO]


def group_attack(units, target, attackers, defenders, hero_hp, hero_name, log, poison, side):
    """Every unit of a group attacks target (a unit, HERO or None for no-target groups),
    one after another. Stops once the target has fallen: the rest stay ready.
    Returns (enemy hero hp, loot)."""
    loot = 0
    for unit in units:
        if unit not in attackers:
            continue  # died on the way (poison)
        if target not in (None, HERO) and target not in defenders:
            break
        hero_hp, dropped = unit_turn(unit, attackers, defenders, hero_hp, hero_name, log,
                                     poison, side, target)
        loot += dropped
        if hero_hp <= 0:
            break
    return hero_hp, loot


def ai_choice(attackers, defenders):
    """The AI's group attack: area attacks first (the wheel), then the support troops,
    then the hardest-hitting group. Returns (units, target) or None if nobody can act."""
    groups = ready_groups(attackers)
    if not groups:
        return None
    rank = {"wheel": 0, "insult": 1, "support": 2}

    def priority(name):
        units = groups[name]
        area = 0 if breathes_fire(units[0]) else 3  # fire, like the wheel, goes first
        return min(rank.get(units[0].ability, 3), area), -sum(u.attack for u in units)

    units = groups[min(groups, key=priority)]
    if not needs_target(units[0]):
        return units, None
    return units, ai_target(units, attackers, defenders)


def ai_target(units, attackers, defenders):
    """Bees: the toughest unpoisoned unit (so the poison has time to work), else the hero.
    Others: their favourite, else the priciest unit the group can kill, else the enemy
    hero if it can be reached, else the weakest unit (focus fire)."""
    options = targets(units[0], defenders)
    # A barrier (Pietr's passive) blocks everything: leave that troop alone if possible
    options = [t for t in options if t == HERO or not t.barrier] or options
    troops = [t for t in options if t != HERO]
    if not troops:
        return options[0] if options else None
    if units[0].ability == "poison":
        fresh = [t for t in troops if t.poison == 0]
        return max(fresh, key=lambda t: t.hp) if fresh else options[-1]
    favourites = [t for t in troops if t.family == units[0].prefers]
    if favourites:
        return favourites[0]
    damage = sum(u.attack for u in units)
    killable = [t for t in troops if t.hp <= damage]
    if killable:
        return max(killable, key=lambda t: t.cost)
    if HERO in options:
        return HERO
    return min(troops, key=lambda t: t.hp)


def fight_round(army, enemy_army, hp, boss_hp, log, you_first=True, poison=None):
    """A whole fight, both sides picked by ai_choice (used by the sim; the game lets you
    pick your side's attacks). Stops as soon as a hero drops. poison: the heroes' poison
    (new_poison), kept between fights. Returns (your hp, boss hp, loot)."""
    poison = poison if poison is not None else new_poison()
    begin_fight(army, enemy_army, poison, log)
    loot = 0
    side = "you" if you_first else "enemy"
    while hp > 0 and boss_hp > 0:
        if side == "you":
            choice = ai_choice(army, enemy_army)
            if choice:
                boss_hp, dropped = group_attack(*choice, army, enemy_army, boss_hp,
                                                "the Goblin King", log, poison, "you")
                loot += dropped
        else:
            choice = ai_choice(enemy_army, army)
            if choice:
                hp, _ = group_attack(*choice, enemy_army, army, hp, "you", log, poison, "enemy")
        if not ready_groups(army) and not ready_groups(enemy_army):
            break
        side = other_side(side)
    if hp > 0 and boss_hp > 0:
        hp, boss_hp = poison_heroes(poison, hp, boss_hp, "the Goblin King", log)
    end_of_fight(army, enemy_army, log=log)
    return hp, boss_hp, loot


def poison_heroes(poison, hp, boss_hp, boss_name, log):
    """End of a fight: poisoned heroes take their poison (one tick). Returns (your hp,
    boss hp)."""
    hps = {"you": hp, "enemy": boss_hp}
    for side, name in (("you", "you"), ("enemy", boss_name)):
        if poison[side]:
            damage, poison[side], poison[side + "_turns"] = poison_tick(poison[side], poison[side + "_turns"])
            hps[side] -= damage
            log.append(f"Poison burns {name} for {damage} damage!")
            if not poison[side]:
                log.append(f"The poison on {name} wears off.")
    return hps["you"], hps["enemy"]


def other_side(side):
    return "enemy" if side == "you" else "you"


def unit_turn(unit, attackers, defenders, hero_hp, hero_name, log, poison=None, side="you",
              target=None):
    """One unit's turn: poison hurts, the Frog may cure, then charge up and attack if
    charged. hero_hp/hero_name: the enemy hero. poison: the heroes' poison (new_poison);
    side: whose unit this is ("you" or "enemy"). target: the unit (or HERO) it attacks;
    None: it picks one itself.
    Returns (hero hp, loot dropped by defenders that died)."""
    loot = 0
    unit.acted = True
    unit.turns += 1
    if unit.poison:
        damage, unit.poison, unit.poison_turns = poison_tick(unit.poison, unit.poison_turns)
        damage = 0 if unit.barrier else damage  # the barrier blocks the poison too
        unit.hp -= damage
        log.append(f"Poison burns {unit.name} for {damage} damage."
                   + ("" if unit.poison else " It wears off."))
        if unit.hp <= 0:
            log.append(f"{unit.name} has fallen!")
            attackers.remove(unit)
            return hero_hp, 0
    if unit.ability == "cure" and unit.turns % CURE_EVERY == 0:
        cure(unit, attackers, poison, side, log)
    if unit.bite:
        hero_hp, loot = kondor_bite(unit, defenders, hero_hp, hero_name, log, poison, side)
    unit.charge += 1
    if unit.charge < attack_cooldown(unit):
        return hero_hp, loot
    unit.charge = 0

    if breathes_fire(unit):
        loot += breathe_fire(unit, defenders, log)
    elif unit.ability == "support":
        hero_hp = kondor_throw(unit, attackers, hero_hp, hero_name, log, poison, side)
    elif unit.ability == "wheel":
        loot += wheel_attack(unit, attackers, defenders, log)
    elif unit.ability == "insult":
        # Insults every Gnome and Archer and pecks one (weakened: double damage at once).
        # Nobody to insult: it just pecks the nearest troop.
        target = insult(unit, defenders, log) or pick_target(unit, defenders)
        if target is not None:
            loot += hit(unit, target, unit.attack, defenders, log)
    else:
        if target is None:
            options = targets(unit, defenders)
            target = options[0] if options else None
        if target == HERO:
            hero_hp = hit_hero(unit, attackers, hero_hp, hero_name, log, poison, side)
        elif target is not None:
            loot += hit(unit, target, unit.attack, defenders, log)
    return hero_hp, loot


def pick_target(unit, defenders):
    """A target picked without being told (the Harpy's peck): a Taunt unit if there is
    one, else its favourite, else the front of the formation, preferring units that
    already had their turn this fight (so every unit gets a chance to act)."""
    troops = [t for t in targets(unit, defenders) if t != HERO]
    troops = [t for t in troops if not t.barrier] or troops  # a barrier blocks it anyway
    favourites = [d for d in troops if d.family == unit.prefers]
    if favourites:
        return favourites[0]
    in_line = [d for d in formation(defenders, "front") + formation(defenders, "back") if d in troops]
    acted = [d for d in in_line if d.acted]
    return (acted or in_line or [None])[0]


def has_goblins(army):
    return any(u.ability == "drunk" for u in army)


def drink(army, log, owner):
    """Before a fight: all of this side's Goblins drink (until the fight ends)."""
    goblins = [u for u in army if u.ability == "drunk"]
    for goblin in goblins:
        goblin.drinking = True
    if goblins:
        log.append(f"{owner} pours another round: {len(goblins)} Goblins drink! "
                   f"+{DRINK_BONUS}% damage, {DRINK_MISS}% misses this fight.")


def ai_drinks(own_hp, own_max, foe_hp, foe_max):
    """The AI's drinking rule: when its HP share is below the other hero's, take the risk."""
    return own_hp / own_max < foe_hp / foe_max


def is_drunk_miss(unit, log):
    if unit.ability != "drunk":
        return False
    roll = random.randint(1, 100)
    if roll > (DRINK_MISS if unit.drinking else DRUNK_MISS):
        return False
    log.append(f"{unit.name} hiccups and swings at thin air! (rolled {roll})")
    return True


def cure(frog, army, poison, side, log):
    """The Frog clears the poison of its whole side, its hero included."""
    poisoned = [u for u in army if u.poison]
    hero_poisoned = poison is not None and poison[side] > 0
    if not poisoned and not hero_poisoned:
        return
    for u in poisoned:
        u.poison = u.poison_turns = 0
    if hero_poisoned:
        poison[side] = poison[side + "_turns"] = 0
    log.append(f"{frog.name} croaks a healing song: the poison is cured!")


def hit_hero(unit, army, hero_hp, hero_name, log, poison=None, side="you"):
    """side: whose unit is hitting; the other hero gets poisoned by Bees."""
    if is_drunk_miss(unit, log):
        return hero_hp
    if mushroom_blocks(poison, other_side(side), unit.name, log):
        return hero_hp
    damage = berserk_damage(unit, unit.attack)
    hero_hp -= damage
    log.append(f"{unit.name} hits {hero_name} for {damage} damage!")
    if unit.ability == "poison" and poison is not None:
        poison[other_side(side)] += 1
        poison[other_side(side) + "_turns"] = POISON_TURNS
        who = "You are" if hero_name == "you" else f"{title(hero_name)} is"
        log.append(f"{who} poisoned! ({poison[other_side(side)]} per fight, "
                   f"for {POISON_TURNS} fights)")
    unit.hp -= HERO_RETALIATION
    log.append(f"{hero_name} fights back for {HERO_RETALIATION} damage!")
    if unit.hp <= 0:
        log.append(f"{unit.name} has fallen!")
        army.remove(unit)
    return hero_hp


def kondor_throw(kondor, army, hero_hp, hero_name, log, poison=None, side="enemy"):
    """The Kondor hurls one Goblin over the battle, straight at the hero. Goodbye, Goblin."""
    goblins = [u for u in army if u.ability == "drunk"]
    if not goblins:
        return hero_hp
    goblin = goblins[0]
    damage = berserk_damage(goblin, goblin.attack) * THROW_MULTIPLIER  # drinking counts, no miss
    army.remove(goblin)
    if mushroom_blocks(poison, other_side(side), f"thrown {goblin.name}", log):
        return hero_hp
    log.append(f"{kondor.name} throws an {goblin.name} at {hero_name} for {damage} damage! "
               f"The Goblin did not survive.")
    return hero_hp - damage


def kondor_bite(kondor, defenders, hero_hp, hero_name, log, poison=None, side="enemy"):
    """Every few rounds the Kondor bites the juiciest target: your priciest unit
    in any row, or you if you have no units. Returns (hero hp, loot dropped)."""
    kondor.bite_charge += 1
    if kondor.bite_charge < kondor.bite_cooldown:
        return hero_hp, 0
    kondor.bite_charge = 0
    if not defenders:
        if mushroom_blocks(poison, other_side(side), kondor.name, log):
            return hero_hp, 0
        log.append(f"{kondor.name} bites {hero_name} for {kondor.bite} damage! Chomp!")
        return hero_hp - kondor.bite, 0
    target = max([d for d in defenders if not d.barrier] or defenders, key=lambda unit: unit.cost)
    log.append(f"{kondor.name} lunges across the battlefield, jaws wide open!")
    return hero_hp, hit(kondor, target, kondor.bite, defenders, log)


def insult(harpy, defenders, log):
    """The Harpy screeches insults at every Gnome and Archer: weakened, they take double
    damage for a while. Returns the one it pecks (one of them, or a Taunt unit if the
    enemy has one), or None."""
    targets = [d for d in defenders if d.family in INSULT_TARGETS]
    if not targets:
        return None
    for target in targets:
        target.weakened = WEAKENED_FIGHTS + 1  # this fight counts too: wears off at fight ends
    log.append(f"{harpy.name} screeches insults at all the Gnomes and Archers! "
               f"They're weakened: double damage for {WEAKENED_FIGHTS} more fights.")
    return pick_target(harpy, defenders if taunters(defenders) else targets)


def breathe_fire(phoenix, defenders, log):
    """A back-row Phoenix breathes fire over every enemy troop (Taunt or not)."""
    if defenders:
        log.append(f"{phoenix.name} breathes fire over the whole enemy army!")
    loot = 0
    for target in list(defenders):
        if target in defenders:
            loot += hit(phoenix, target, phoenix.fire, defenders, log)
    return loot


def wheel_attack(skelly, army, defenders, log):
    """Hits the front row (at most WHEEL_TARGETS troops, from the middle out). With a Kondor
    around, the wheel rolls down its back, over the front row and into the back row, harder."""
    damage = skelly.attack
    row = "front" if row_of(defenders, "front") else "back"
    if has_kondor(army) and row_of(defenders, "back"):
        damage = damage * WHEEL_COMBO // 100
        row = "back"
        log.append(f"{skelly.name} rolls the wheel down the Kondor's back!")
    elif defenders:
        log.append(f"{skelly.name} launches the wheel!")
    targets = formation(defenders, row)[:WHEEL_TARGETS]
    loot = 0
    for target in targets:
        loot += hit(skelly, target, damage, defenders, log)
    return loot


def hit(unit, target, damage, defenders, log):
    """One unit hits another. Returns the chips the target dropped (if it died), else 0."""
    if is_drunk_miss(unit, log):
        return 0
    if target.barrier:
        log.append(f"{target.name}'s barrier blocks the {unit.name}'s attack!")
        return 0
    if unit.ability == "wheel" and target.shell:
        target.shell = False
        log.append(f"The {target.name}'s shell blocks the wheel and cracks!")
        return 0
    damage = berserk_damage(unit, damage)
    effective = " (berserk)" if unit.berserk and unit.role == "melee" else ""
    if target.family == unit.prefers:
        damage *= BONUS_MULTIPLIER
        effective += " Super effective!"
    if target.weakened:
        damage *= WEAKENED_MULTIPLIER
        effective += " (weakened)"
    target.hp -= damage
    log.append(f"{unit.name} hits {target.name} for {damage} damage.{effective}")
    if target.hp > 0:
        if unit.ability == "poison":
            target.poison += 1
            target.poison_turns = POISON_TURNS
            log.append(f"{target.name} is poisoned! ({target.poison} per turn, "
                       f"for {POISON_TURNS} turns)")
        return 0

    if not fall(target, defenders, log):
        return 0
    return drop_loot(target, log)


def fall(target, defenders, log):
    """A unit at 0 HP: a Phoenix may rise from the ashes, anything else leaves the field.
    Returns True if it's gone."""
    if target.ability == "rebirth":
        roll = random.randint(1, 100)
        if roll <= target.rebirth:
            target.hp = target.max_hp // 2
            log.append(f"{target.name} rises from the ashes with {target.hp} hp! "
                       f"(rolled {roll}, needed {target.rebirth} or less)")
            return False
        log.append(f"{target.name} stays in the ashes. (rolled {roll})")
    log.append(f"{target.name} has fallen!")
    defenders.remove(target)
    return True


def harm(target, damage, defenders, log, source):
    """Damage from an effect card (no attacker, no loot): `source` names it in the log."""
    if target.barrier:
        log.append(f"{target.name}'s barrier blocks the {source}!")
        return
    target.hp -= damage
    log.append(f"{source} hits {target.name} for {damage} damage.")
    if target.hp <= 0:
        fall(target, defenders, log)


def give_barrier(unit, log, owner):
    """Pietr's passive (rules.gives_barrier): one troop is shielded from all damage for the
    next fight. One at a time: no stacking."""
    unit.barrier = True
    log.append(f"{owner}'s Ace! A shimmering barrier shields {unit.name} for the next fight.")


def ai_barrier(army):
    """The AI shields its priciest troop (not the Protective Wall)."""
    troops = [u for u in army if u.ability != "wall"]
    return max(troops, key=lambda u: u.cost) if troops else None


def berserk_damage(unit, damage):
    """Jungle Juice: a berserk melee troop deals JUICE_BONUS % more; a drinking Goblin
    DRINK_BONUS % more."""
    if unit.berserk and unit.role == "melee":
        damage = damage * (100 + JUICE_BONUS) // 100
    if unit.drinking:  # a Goblin made to drink (part B #7)
        damage = damage * (100 + DRINK_BONUS) // 100
    return damage


def drop_loot(unit, log):
    """Only called when your units kill an enemy, so folds and retaliation never drop any."""
    if not unit.loot:
        return 0
    roll = random.randint(1, 100)
    if roll > unit.loot:
        return 0
    log.append(f"The {unit.name} drops {LOOT_CHIPS} chips! (rolled {roll}, needed {unit.loot} or less)")
    return LOOT_CHIPS


def fold_penalty(army, log):
    for unit in list(army):
        unit.hp -= FOLD_DAMAGE
        log.append(f"{unit.name} suffers {FOLD_DAMAGE} damage while retreating.")
        if unit.hp <= 0:
            log.append(f"{unit.name} has fallen!")
            army.remove(unit)


# ---------- Heroes ----------
# You pick a hero at the start of a run; the other one is the boss.
# name: how the logs call the hero ("Pietr hits the Goblin King for 5 damage!")

def pietr_wish(army, opponent, boss_level=1):
    """The troop Pietr wants most: Archers against a Kondor, a Phoenix against Skellies,
    a Turtle for every 3 other troops (boss 2+), Gnomes otherwise."""
    count = lambda units, name: sum(1 for unit in units if unit.family == name)
    if count(opponent, "Bulbous Kondor") and count(army, "Elven Archer") < 2:
        return ARCHER
    if count(opponent, "Mr Skelly") >= 2 and not count(army, "Phoenix"):
        return PHOENIX
    others = len(army) - count(army, "Turtle")
    if boss_level >= 2 and count(army, "Turtle") < (others + 2) // 3:
        return TURTLE
    return GNOME


def goblin_wish(army, opponent, boss_level=1):
    """The troop the Goblin King wants most."""
    names = [unit.family for unit in army]
    insultable = sum(1 for unit in opponent if unit.family in INSULT_TARGETS)
    # A Kondor once there's an army for it to help
    if "Bulbous Kondor" not in names and len(army) >= 3:
        return KONDOR
    # About one Skelly for every 3 of your units
    if names.count("Mr Skelly") < max(1, len(opponent) // 3):
        return SKELLY
    # From boss 2: a Harpy for every 3 Gnomes and Archers you have
    if boss_level >= 2 and names.count("Harpy") < insultable // 3:
        return HARPY
    return GOBLIN


# The two armies are balanced against each other (sim: about the same win rate whichever
# hero you play). The boss's handicap is rules.BOSS_MANA_RATE.
HEROES = {
    "pietr": {"name": "Pietr", "units": PIETR_UNITS, "wish": pietr_wish},
    "goblin_king": {"name": "the Goblin King", "units": GOBLIN_UNITS, "wish": goblin_wish},
}
OTHER_HERO = {"pietr": "goblin_king", "goblin_king": "pietr"}


def title(name):
    """For the start of a sentence: "the Goblin King" -> "The Goblin King"."""
    return name[0].upper() + name[1:]


# ---------- AI shopping ----------

def ai_play(hero, mana, deck, army, opponent, log, boss_level=1, fortifies=1, cap=MAX_TROOPS):
    """An AI side plays troop cards from its hand (deck.hand; deck.py) before a fight: the
    troop it wants most, otherwise the priciest it can afford. It saves up if a wanted
    troop is in its hand and nearly affordable. With a full field it heals its hurt troops
    and fortifies at most `fortifies` times (the boss: once per poker game, so it doesn't
    sink all its mana into one troop). Effect cards: effects.ai_play_effects, after this.
    Returns (mana left, the cards it played)."""
    owner = title(hero["name"])
    played = []
    fortified = 0
    while True:
        troops = [c for c in deck.hand if c.get("kind") != "effect"]
        if field_full(army, cap):  # the cap: reinforce instead (heal the hurt, fortify once)
            healing = any(u.hp < u.max_hp for u in army if u.ability != "wall")
            mana, card = ai_reinforce(mana, troops, army, log, owner, fortified < fortifies)
            if card is None:
                break
            fortified += 0 if healing else 1
        else:
            wish = hero["wish"](army, opponent, boss_level)
            affordable = [c for c in troops if c["cost"] <= mana]
            wished = [c for c in troops if family(c) == wish["name"]]
            if wished and not any(c in affordable for c in wished) and mana >= wished[0]["cost"] // 2:
                log.append(f"{owner} is saving up for a {wished[0]['name']}...")
                break
            if not affordable:
                break
            wanted = [c for c in affordable if family(c) == wish["name"]]
            card = wanted[0] if wanted else max(affordable, key=lambda c: c["cost"])
            mana = buy_unit(card, army, mana, log, owner, cap=cap)
            deck.summoned(card, army[-1])  # its card goes to the graveyard when it dies
        deck.play(card)
        played.append(card)
    return mana, played
