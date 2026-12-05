class_name Units
extends RefCounted
## Unit types and the fight between two armies. Port of prototype/units.py.
##
## Targeting: every unit (archers included) can attack any enemy unit, in either row, or
## the enemy hero, EXCEPT while the enemy has a unit with Taunt (the tanks, and the
## Protective Wall): then it must attack a Taunt unit first. Rows still matter for the
## wheel (it rolls over the front row) and for where units stand. A unit with a favourite
## target ("prefers") deals double damage to it.

# ---------- Settings (placeholder numbers, tune later) ----------

const REBIRTH_CHANCE := 30    # % chance a fallen Phoenix is reborn with half its hp
const BONUS_MULTIPLIER := 2   # damage against the unit you're strong against
const HERO_RETALIATION := 2   # hero fights back so units don't survive indefinitely
const FOLD_DAMAGE := 10       # folding hurts the folder's units a little

const DRUNK_MISS := 10        # % chance an Inebriated Goblin misses
# Drinking (part B #7): before a fight a side may make its Goblins drink (drink): for that
# fight they deal DRINK_BONUS % more damage but miss DRINK_MISS % of the time. A Goblin the
# Kondor throws gets the bonus and never misses. The AI drinks when it's losing (ai_drinks).
const DRINK_BONUS := 50
const DRINK_MISS := 30
const THROW_MULTIPLIER := 3   # a thrown Goblin hits your hero for 3x its attack (and dies)
const WHEEL_COMBO := 150      # % damage when the wheel rolls down a Kondor's back (was 2x)
const WHEEL_TARGETS := 3      # the wheel hits at most this many troops of the row (part B #8)
const WEAKENED_MULTIPLIER := 2  # an insulted (weakened) unit takes double damage...
const WEAKENED_FIGHTS := 2      # ...for the rest of this fight and the next 2
const LOOT_CHIPS := 25        # chips a unit drops when your units kill it (chance: "loot")
const INSULT_TARGETS := ["Gnome", "Elven Archer"]  # who the Harpy's insults hurt
# Poison (the Bees): every hit adds 1 poison to the target, unit or hero, and sets it to
# last POISON_TURNS more ticks. A poisoned unit takes its poison as damage at the start of
# each of its turns; a poisoned hero at the end of each fight. After POISON_TURNS ticks
# without a new sting it wears off. The Frog cures its whole side (hero included) every
# CURE_EVERY turns of its own, and still attacks.
# The troop cap: at most MAX_TROOPS units per side on the field (the Protective Wall doesn't
# count). Playing a troop card when your field is full reinforces one of your troops
# instead: it heals to full, or if it's unhurt it gains FORTIFY % max HP. Dead troops are
# gone; to field another you need another card.
const JUICE_BONUS := 50    # % more damage for berserk melee troops (Jungle Juice)
const MAX_TROOPS := 6
const FORTIFY := 25
const POISON_TURNS := 3
const CURE_EVERY := 3
const FIRE_COOLDOWN := 3    # a back-row Phoenix breathes fire every this many fights (part B #6)

# The Protective Wall (the effect card of that name, effects.gd): a 20 HP wall with Taunt
# (it must be attacked first). It doesn't attack, doesn't count toward MAX_TROOPS and
# crumbles at the end of the fight. One at a time.
const PROTECTIVE_WALL := {"name": "Protective Wall", "role": "tank", "key": "wall", "cost": 0,
	"attack": 0, "hp": 20, "cooldown": 1, "rows": ["front"], "ability": "wall", "taunt": true}

# Where units stand in a row, from the middle of the field outwards ("cheap melee": melee
# units costing less than CHEAP_MELEE, the super frontliners). Units nearer the middle
# are also hit first.
const CHEAP_MELEE := 50
const BANDS := {"front": ["cheap melee", "melee", "tank", "support", "ranged"],
	"back": ["ranged", "support", "cheap melee", "melee", "tank"]}

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
# Every troop (and its variants) is a card in the hero's collection; both sides build a deck
# of 20 or more cards from it (troop_deck.gd).
# role: "support", "melee", "ranged" or "tank": turn order and place in the row (formation)
# loot: % chance to drop LOOT_CHIPS chips when killed by the player's units

# abilities: see units.py ("shell": the first wheel hit does nothing but cracks the shell,
# "insult": weakens every Gnome and Archer, then hits one, else hits the nearest troop,
# "poison": every hit poisons the target, "cure": every CURE_EVERY turns, clears the
# poison of its side and hero)
const GNOME := {"name": "Gnome", "role": "melee", "key": "gnome", "cost": 25, "attack": 18, "hp": 14, "cooldown": 1,
	"rows": ["front"], "loot": 5}
const ARCHER := {"name": "Elven Archer", "role": "ranged", "key": "archer", "cost": 70, "attack": 54, "hp": 18, "cooldown": 2,
	"rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10}
const PHOENIX := {"name": "Phoenix", "role": "melee", "key": "phoenix", "cost": 100, "attack": 44, "hp": 35, "cooldown": 1, "fire": 33, "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15}
const TURTLE := {"name": "Turtle", "role": "tank", "key": "turtle", "cost": 50, "attack": 18, "hp": 40, "cooldown": 1,
	"rows": ["front"], "ability": "shell", "loot": 10, "taunt": true}
# Newer troops: plain stats for now (tricks later). Tuned with python sim.py cards
const FROG := {"name": "Mini Battle Frog", "role": "melee", "key": "frog", "cost": 30, "attack": 24, "hp": 12, "cooldown": 1,
	"rows": ["front"], "ability": "cure", "loot": 5}
const PIRANHA := {"name": "Piranha Plant", "role": "melee", "key": "piranha", "cost": 60, "attack": 48, "hp": 30, "cooldown": 2,
	"rows": ["front"], "loot": 10}  # in the back row it was too weak (sim)
const BEAR := {"name": "Giant Mechanical Bear", "role": "tank", "key": "bear", "cost": 130, "attack": 102, "hp": 70,
	"cooldown": 2, "rows": ["front"], "loot": 15, "taunt": true}
# Variants: every troop has two more cards, the same troop in other colours with slightly
# different stats (same ability, rows, cooldown, favourite target and price): 7 troops + 14
# variants = 21 troop cards per hero. The third variants are not in the default deck. A variant counts as its base troop wherever a troop is
# named (favourite targets, Harpy insults, the AI's wishes: see `family`) and shares its
# shop upgrades and sounds (base_key). hue: how far its drawing's colours turn round the
# colour wheel (UnitArt).
# Generated from prototype/units.py (PIETR_VARIANTS(_3), GOBLIN_VARIANTS(_3)): keep them the same.
const GNOME_BRAWLER := {"name": "Gnome Brawler", "role": "melee", "key": "gnome_brawler", "cost": 25, "attack": 24, "hp": 11, "cooldown": 1, "rows": ["front"], "loot": 5, "base": "Gnome", "base_key": "gnome", "hue": 0.35}
const LONGBOW := {"name": "Elven Longbow", "role": "ranged", "key": "longbow", "cost": 70, "attack": 66, "hp": 15, "cooldown": 2, "rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10, "base": "Elven Archer", "base_key": "archer", "hue": 0.55}
const FROST_PHOENIX := {"name": "Frost Phoenix", "role": "melee", "key": "frost_phoenix", "cost": 100, "attack": 36, "hp": 42, "cooldown": 1, "fire": 27, "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15, "base": "Phoenix", "base_key": "phoenix", "hue": 0.55}
const SNAPPING_TURTLE := {"name": "Snapping Turtle", "role": "tank", "key": "snapping_turtle", "cost": 50, "attack": 30, "hp": 34, "cooldown": 1, "rows": ["front"], "ability": "shell", "loot": 10, "base": "Turtle", "base_key": "turtle", "hue": 0.75, "taunt": true}
const TOAD := {"name": "Mini Battle Toad", "role": "melee", "key": "toad", "cost": 30, "attack": 18, "hp": 15, "cooldown": 1, "rows": ["front"], "ability": "cure", "loot": 5, "base": "Mini Battle Frog", "base_key": "frog", "hue": 0.6}
const FLYTRAP := {"name": "Venus Flytrap", "role": "melee", "key": "flytrap", "cost": 60, "attack": 60, "hp": 25, "cooldown": 2, "rows": ["front"], "loot": 10, "base": "Piranha Plant", "base_key": "piranha", "hue": 0.4}
const PANDA := {"name": "Giant Mechanical Panda", "role": "tank", "key": "panda", "cost": 130, "attack": 84, "hp": 80, "cooldown": 2, "rows": ["front"], "loot": 15, "base": "Giant Mechanical Bear", "base_key": "bear", "hue": 0.5, "taunt": true}
const SHIELDBEARER := {"name": "Gnome Shieldbearer", "role": "melee", "key": "shieldbearer", "cost": 25, "attack": 14, "hp": 21, "cooldown": 1, "rows": ["front"], "loot": 5, "base": "Gnome", "base_key": "gnome", "hue": 0.7, "tier": 3}
const ELVEN_SCOUT := {"name": "Elven Scout", "role": "ranged", "key": "elven_scout", "cost": 70, "attack": 50, "hp": 24, "cooldown": 2, "rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10, "base": "Elven Archer", "base_key": "archer", "hue": 0.2, "tier": 3}
const EMBER_PHOENIX := {"name": "Ember Phoenix", "role": "melee", "key": "ember_phoenix", "cost": 100, "attack": 57, "hp": 33, "cooldown": 1, "fire": 43, "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15, "base": "Phoenix", "base_key": "phoenix", "hue": 0.85, "tier": 3}
const TORTOISE := {"name": "Giant Tortoise", "role": "tank", "key": "tortoise", "cost": 50, "attack": 15, "hp": 57, "cooldown": 1, "rows": ["front"], "ability": "shell", "loot": 10, "taunt": true, "base": "Turtle", "base_key": "turtle", "hue": 0.3, "tier": 3}
const TREE_FROG := {"name": "Tree Frog", "role": "melee", "key": "tree_frog", "cost": 30, "attack": 32, "hp": 11, "cooldown": 1, "rows": ["front"], "ability": "cure", "loot": 5, "base": "Mini Battle Frog", "base_key": "frog", "hue": 0.2, "tier": 3}
const STRANGLER_VINE := {"name": "Strangler Vine", "role": "melee", "key": "strangler_vine", "cost": 60, "attack": 44, "hp": 40, "cooldown": 2, "rows": ["front"], "loot": 10, "base": "Piranha Plant", "base_key": "piranha", "hue": 0.8, "tier": 3}
const POLAR_BEAR := {"name": "Clockwork Polar Bear", "role": "tank", "key": "polar_bear", "cost": 130, "attack": 132, "hp": 66, "cooldown": 2, "rows": ["front"], "loot": 15, "taunt": true, "base": "Giant Mechanical Bear", "base_key": "bear", "hue": 0.2, "tier": 3}
const PIETR_VARIANTS_3 := [SHIELDBEARER, ELVEN_SCOUT, EMBER_PHOENIX, TORTOISE, TREE_FROG, STRANGLER_VINE, POLAR_BEAR]
const GNOME_VETERAN := {"name": "Gnome Veteran", "role": "melee", "key": "gnome_veteran", "cost": 25, "attack": 20, "hp": 16, "cooldown": 1, "rows": ["front"], "loot": 5, "base": "Gnome", "base_key": "gnome", "hue": 0.12, "tier": 4}
const ELVEN_RANGER := {"name": "Elven Ranger", "role": "ranged", "key": "elven_ranger", "cost": 70, "attack": 60, "hp": 20, "cooldown": 2, "rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10, "base": "Elven Archer", "base_key": "archer", "hue": 0.85, "tier": 4}
const GOLDEN_PHOENIX := {"name": "Golden Phoenix", "role": "melee", "key": "golden_phoenix", "cost": 100, "attack": 49, "hp": 39, "cooldown": 1, "fire": 37, "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15, "base": "Phoenix", "base_key": "phoenix", "hue": 0.15, "tier": 4}
const IRON_TURTLE := {"name": "Iron Turtle", "role": "tank", "key": "iron_turtle", "cost": 50, "attack": 20, "hp": 45, "cooldown": 1, "rows": ["front"], "ability": "shell", "loot": 10, "taunt": true, "base": "Turtle", "base_key": "turtle", "hue": 0.6, "tier": 4}
const ROYAL_FROG := {"name": "Royal Battle Frog", "role": "melee", "key": "royal_frog", "cost": 30, "attack": 27, "hp": 13, "cooldown": 1, "rows": ["front"], "ability": "cure", "loot": 5, "base": "Mini Battle Frog", "base_key": "frog", "hue": 0.9, "tier": 4}
const KING_PIRANHA := {"name": "King Piranha", "role": "melee", "key": "king_piranha", "cost": 60, "attack": 54, "hp": 34, "cooldown": 2, "rows": ["front"], "loot": 10, "base": "Piranha Plant", "base_key": "piranha", "hue": 0.65, "tier": 4}
const STEAM_BEAR := {"name": "Steam Bear", "role": "tank", "key": "steam_bear", "cost": 130, "attack": 114, "hp": 78, "cooldown": 2, "rows": ["front"], "loot": 15, "taunt": true, "base": "Giant Mechanical Bear", "base_key": "bear", "hue": 0.08, "tier": 4}
const PIETR_VARIANTS_4 := [GNOME_VETERAN, ELVEN_RANGER, GOLDEN_PHOENIX, IRON_TURTLE, ROYAL_FROG, KING_PIRANHA, STEAM_BEAR]
const PIETR_UNITS := [GNOME, ARCHER, PHOENIX, TURTLE, FROG, PIRANHA, BEAR,
	GNOME_BRAWLER, LONGBOW, FROST_PHOENIX, SNAPPING_TURTLE, TOAD, FLYTRAP, PANDA,
	SHIELDBEARER, ELVEN_SCOUT, EMBER_PHOENIX, TORTOISE, TREE_FROG, STRANGLER_VINE, POLAR_BEAR,
	GNOME_VETERAN, ELVEN_RANGER, GOLDEN_PHOENIX, IRON_TURTLE, ROYAL_FROG, KING_PIRANHA, STEAM_BEAR]

const GOBLIN := {"name": "Inebriated Goblin", "role": "melee", "key": "goblin", "cost": 20, "attack": 31, "hp": 10, "cooldown": 1,
	"rows": ["front"], "ability": "drunk", "loot": 5}
const SKELLY := {"name": "Mr Skelly", "role": "ranged", "key": "skelly", "cost": 60, "attack": 18, "hp": 18, "cooldown": 3,
	"rows": ["back"], "ability": "wheel", "loot": 10}
const KONDOR := {"name": "Bulbous Kondor", "role": "tank", "key": "kondor", "cost": 100, "attack": 0, "hp": 65, "cooldown": 2,
	"rows": ["front"], "ability": "support", "bite": 140, "bite_cooldown": 4, "loot": 15, "taunt": true}
const HARPY := {"name": "Harpy", "role": "support", "key": "harpy", "cost": 40, "attack": 23, "hp": 13, "cooldown": 2,
	"rows": ["back"], "ability": "insult", "loot": 10}
const BEES := {"name": "Swarm of Bees", "role": "melee", "key": "bees", "cost": 25, "attack": 31, "hp": 12, "cooldown": 1,
	"rows": ["front"], "ability": "poison", "loot": 5}
const HELICOPTER := {"name": "Helicopter", "role": "ranged", "key": "helicopter", "cost": 70, "attack": 78, "hp": 26,
	"cooldown": 2, "rows": ["back"], "loot": 10}
const HORSEMAN := {"name": "Headless Horseman", "role": "melee", "key": "horseman", "cost": 130, "attack": 140, "hp": 73,
	"cooldown": 2, "rows": ["front"], "loot": 15}
const HUNGOVER_GOBLIN := {"name": "Hungover Goblin", "role": "melee", "key": "hungover_goblin", "cost": 20, "attack": 23, "hp": 13, "cooldown": 1, "rows": ["front"], "ability": "drunk", "loot": 5, "base": "Inebriated Goblin", "base_key": "goblin", "hue": 0.6}
const MRS_SKELLY := {"name": "Mrs Skelly", "role": "ranged", "key": "mrs_skelly", "cost": 60, "attack": 24, "hp": 16, "cooldown": 3, "rows": ["back"], "ability": "wheel", "loot": 10, "base": "Mr Skelly", "base_key": "skelly", "hue": 0.8}
const BALD_KONDOR := {"name": "Bald Kondor", "role": "tank", "key": "bald_kondor", "cost": 100, "attack": 0, "hp": 55, "cooldown": 2, "rows": ["front"], "ability": "support", "bite": 172, "bite_cooldown": 4, "loot": 15, "base": "Bulbous Kondor", "base_key": "kondor", "hue": 0.5, "taunt": true}
const SHRIEKING_HARPY := {"name": "Shrieking Harpy", "role": "support", "key": "shrieking_harpy", "cost": 40, "attack": 16, "hp": 17, "cooldown": 2, "rows": ["back"], "ability": "insult", "loot": 10, "base": "Harpy", "base_key": "harpy", "hue": 0.4}
const WASPS := {"name": "Swarm of Wasps", "role": "melee", "key": "wasps", "cost": 25, "attack": 39, "hp": 9, "cooldown": 1, "rows": ["front"], "ability": "poison", "loot": 5, "base": "Swarm of Bees", "base_key": "bees", "hue": 0.9}
const GYROCOPTER := {"name": "Gyrocopter", "role": "ranged", "key": "gyrocopter", "cost": 70, "attack": 62, "hp": 32, "cooldown": 2, "rows": ["back"], "loot": 10, "base": "Helicopter", "base_key": "helicopter", "hue": 0.5}
const HORSEWOMAN := {"name": "Headless Horsewoman", "role": "melee", "key": "horsewoman", "cost": 130, "attack": 164, "hp": 62, "cooldown": 2, "rows": ["front"], "loot": 15, "base": "Headless Horseman", "base_key": "horseman", "hue": 0.75}
const ROWDY_GOBLIN := {"name": "Rowdy Goblin", "role": "melee", "key": "rowdy_goblin", "cost": 20, "attack": 42, "hp": 9, "cooldown": 1, "rows": ["front"], "ability": "drunk", "loot": 5, "base": "Inebriated Goblin", "base_key": "goblin", "hue": 0.25, "tier": 3}
const SKELLY_JR := {"name": "Skelly Jr", "role": "ranged", "key": "skelly_jr", "cost": 60, "attack": 17, "hp": 26, "cooldown": 3, "rows": ["back"], "ability": "wheel", "loot": 10, "base": "Mr Skelly", "base_key": "skelly", "hue": 0.3, "tier": 3}
const PLUMP_KONDOR := {"name": "Plump Kondor", "role": "tank", "key": "plump_kondor", "cost": 100, "attack": 0, "hp": 86, "cooldown": 2, "rows": ["front"], "ability": "support", "bite": 127, "bite_cooldown": 4, "loot": 15, "taunt": true, "base": "Bulbous Kondor", "base_key": "kondor", "hue": 0.15, "tier": 3}
const OLD_HARPY := {"name": "Old Harpy", "role": "support", "key": "old_harpy", "cost": 40, "attack": 32, "hp": 11, "cooldown": 2, "rows": ["back"], "ability": "insult", "loot": 10, "base": "Harpy", "base_key": "harpy", "hue": 0.75, "tier": 3}
const HORNETS := {"name": "Swarm of Hornets", "role": "melee", "key": "hornets", "cost": 25, "attack": 28, "hp": 16, "cooldown": 1, "rows": ["front"], "ability": "poison", "loot": 5, "base": "Swarm of Bees", "base_key": "bees", "hue": 0.5, "tier": 3}
const WAR_BLIMP := {"name": "War Blimp", "role": "ranged", "key": "war_blimp", "cost": 70, "attack": 57, "hp": 42, "cooldown": 2, "rows": ["back"], "loot": 10, "base": "Helicopter", "base_key": "helicopter", "hue": 0.2, "tier": 3}
const HEADLESS_KNIGHT := {"name": "Headless Knight", "role": "melee", "key": "headless_knight", "cost": 130, "attack": 132, "hp": 94, "cooldown": 2, "rows": ["front"], "loot": 15, "base": "Headless Horseman", "base_key": "horseman", "hue": 0.3, "tier": 3}
const GOBLIN_VARIANTS_3 := [ROWDY_GOBLIN, SKELLY_JR, PLUMP_KONDOR, OLD_HARPY, HORNETS, WAR_BLIMP, HEADLESS_KNIGHT]
const SOZZLED_GOBLIN := {"name": "Sozzled Goblin", "role": "melee", "key": "sozzled_goblin", "cost": 20, "attack": 35, "hp": 11, "cooldown": 1, "rows": ["front"], "ability": "drunk", "loot": 5, "base": "Inebriated Goblin", "base_key": "goblin", "hue": 0.45, "tier": 4}
const SIR_SKELLY := {"name": "Sir Skelly", "role": "ranged", "key": "sir_skelly", "cost": 60, "attack": 20, "hp": 20, "cooldown": 3, "rows": ["back"], "ability": "wheel", "loot": 10, "base": "Mr Skelly", "base_key": "skelly", "hue": 0.6, "tier": 4}
const ROYAL_KONDOR := {"name": "Royal Kondor", "role": "tank", "key": "royal_kondor", "cost": 100, "attack": 0, "hp": 73, "cooldown": 2, "rows": ["front"], "ability": "support", "bite": 157, "bite_cooldown": 4, "loot": 15, "taunt": true, "base": "Bulbous Kondor", "base_key": "kondor", "hue": 0.7, "tier": 4}
const HARPY_QUEEN := {"name": "Harpy Queen", "role": "support", "key": "harpy_queen", "cost": 40, "attack": 26, "hp": 15, "cooldown": 2, "rows": ["back"], "ability": "insult", "loot": 10, "base": "Harpy", "base_key": "harpy", "hue": 0.2, "tier": 4}
const KILLER_BEES := {"name": "Killer Bees", "role": "melee", "key": "killer_bees", "cost": 25, "attack": 35, "hp": 13, "cooldown": 1, "rows": ["front"], "ability": "poison", "loot": 5, "base": "Swarm of Bees", "base_key": "bees", "hue": 0.15, "tier": 4}
const BATTLE_COPTER := {"name": "Battle Copter", "role": "ranged", "key": "battle_copter", "cost": 70, "attack": 87, "hp": 29, "cooldown": 2, "rows": ["back"], "loot": 10, "base": "Helicopter", "base_key": "helicopter", "hue": 0.85, "tier": 4}
const HEADLESS_DUKE := {"name": "Headless Duke", "role": "melee", "key": "headless_duke", "cost": 130, "attack": 157, "hp": 82, "cooldown": 2, "rows": ["front"], "loot": 15, "base": "Headless Horseman", "base_key": "horseman", "hue": 0.6, "tier": 4}
const GOBLIN_VARIANTS_4 := [SOZZLED_GOBLIN, SIR_SKELLY, ROYAL_KONDOR, HARPY_QUEEN, KILLER_BEES, BATTLE_COPTER, HEADLESS_DUKE]
const GOBLIN_UNITS := [GOBLIN, SKELLY, KONDOR, HARPY, BEES, HELICOPTER, HORSEMAN,
	HUNGOVER_GOBLIN, MRS_SKELLY, BALD_KONDOR, SHRIEKING_HARPY, WASPS, GYROCOPTER, HORSEWOMAN,
	ROWDY_GOBLIN, SKELLY_JR, PLUMP_KONDOR, OLD_HARPY, HORNETS, WAR_BLIMP, HEADLESS_KNIGHT,
	SOZZLED_GOBLIN, SIR_SKELLY, ROYAL_KONDOR, HARPY_QUEEN, KILLER_BEES, BATTLE_COPTER, HEADLESS_DUKE]

# You pick a hero at the start of a run; the other one is the boss.
# name: how the logs call the hero. The two armies are balanced against each other
# (sim: about the same win rate whichever hero you play). The boss's handicap is
# Rules.BOSS_MANA_RATE.
const HEROES := {
	"pietr": {"name": "Pietr", "units": PIETR_UNITS},
	"goblin_king": {"name": "the Goblin King", "units": GOBLIN_UNITS},
}
const OTHER_HERO := {"pietr": "goblin_king", "goblin_king": "pietr"}

# What each row means for a unit that can choose (shown in the placement popup)
const ROW_HELP := {
	"front": "Front row: in the way of Mr Skelly's wheel.",
	"back": "Back row: safe from the wheel (unless a Kondor rolls it down its back).",
}


static func troop_count(army: Array) -> int:
	# Troops on the field, for the cap (a Protective Wall doesn't count).
	return army.filter(func(u): return u.ability != "wall").size()


static func field_full(army: Array, cap := MAX_TROOPS) -> bool:
	# cap: this side's troop cap (MAX_TROOPS + Bigger Camp, shop.gd; the boss: its bonuses)
	return troop_count(army) >= cap


static func buy_unit(unit_type: Dictionary, army: Array, mana: int, log: Array,
		owner: String, row := "", cap := MAX_TROOPS) -> int:
	if mana < unit_type["cost"]:
		log.append("Not enough mana.")
		return mana
	if field_full(army, cap):
		log.append("The field is full (%d troops): reinforce a troop instead." % cap)
		return mana
	var unit := Unit.new(unit_type, row)
	army.append(unit)
	log.append("%s recruits a %s (%s row)!" % [owner, unit.name, unit.row])
	return mana - unit_type["cost"]


# Before the fight (playtest round 2, #3): a troop summoned since the last fight can still be
# taken back (full refund; the caller puts its card back in the hand: TroopDeck.take_back) or,
# if it can stand in either row (the Phoenix), moved to the other row. Once the fight starts
# it stays. main.gd keeps track of which troops are new.

static func take_back(unit: Unit, army: Array, mana: int, log: Array, owner: String) -> int:
	# A troop summoned since the last fight leaves the field. Returns mana (refunded).
	army.erase(unit)
	log.append("%s takes back the %s: +%d mana." % [owner, unit.name, unit.cost])
	return mana + unit.cost


static func move_row(unit: Unit, log: Array, owner: String) -> bool:
	# Moves a troop that can stand in either row to the other one. Returns true if it moved.
	var others := unit.rows.filter(func(r): return r != unit.row)
	if others.is_empty():
		return false
	unit.row = others[0]
	log.append("%s moves the %s to the %s row." % [owner, unit.name, unit.row])
	return true





static func reinforce_preview(unit: Unit) -> Array:
	# What reinforcing this troop would do, before it's done: ["heal", hp now, hp after] if
	# it's hurt, else ["fortify", max HP now, max HP after].
	if unit.hp < unit.max_hp:
		return ["heal", unit.hp, unit.max_hp]
	return ["fortify", unit.max_hp, unit.max_hp + max(1, unit.max_hp * FORTIFY / 100)]


static func preview_text(unit: Unit) -> String:
	# "Gnome: heal 6 → 14/14" or "Gnome: fortify, max HP 14 → 18" (#2)
	var p := reinforce_preview(unit)
	if p[0] == "heal":
		return "%s: heal %d → %d/%d" % [unit.name, p[1], p[2], p[2]]
	return "%s: fortify, max HP %d → %d" % [unit.name, p[1], p[2]]


static func reinforce(unit: Unit, card: Dictionary, mana: int, log: Array, owner: String) -> int:
	# Play a troop card on one of your troops (the field is full): it heals to full, or if
	# it's unhurt it gains FORTIFY % max HP. Costs the card's price. Returns mana left.
	if mana < card["cost"]:
		log.append("Not enough mana.")
		return mana
	var preview := reinforce_preview(unit)
	if preview[0] == "heal":
		log.append("%s heals %s to full HP (%d)." % [owner, unit.name, unit.max_hp])
		unit.hp = unit.max_hp
	else:
		var gain: int = preview[2] - preview[1]
		unit.max_hp += gain
		unit.hp += gain
		unit.fortified += 1
		log.append("%s fortifies %s: +%d max HP (%d)." % [owner, unit.name, gain, unit.max_hp])
	return mana - card["cost"]


static func ai_reinforce(mana: int, cards: Array, army: Array, log: Array, owner: String,
		fortify := true) -> Array:
	# The AI reinforces one troop with its cheapest affordable card: the most hurt one, or
	# (if nobody is hurt and fortify is allowed) its priciest. Returns [mana, card or null].
	var affordable := cards.filter(func(c): return c["cost"] <= mana)
	affordable.sort_custom(func(a, b): return a["cost"] < b["cost"])
	var troops := army.filter(func(u): return u.ability != "wall")
	if affordable.is_empty() or troops.is_empty():
		return [mana, null]
	var hurt := troops.filter(func(u): return u.hp < u.max_hp)
	var unit: Unit
	if not hurt.is_empty():
		hurt.sort_custom(func(a, b): return float(a.hp) / a.max_hp < float(b.hp) / b.max_hp)
		unit = hurt[0]
	elif fortify:
		troops.sort_custom(func(a, b): return a.cost > b.cost)
		unit = troops[0]
	else:
		return [mana, null]
	return [reinforce(unit, affordable[0], mana, log, owner), affordable[0]]


static func row_of(army: Array, row: String) -> Array:
	return army.filter(func(unit): return unit.row == row)


static func band(unit: Unit) -> String:
	# The unit's place in its row: cheap melee units are the super frontliners.
	if unit.role == "melee" and unit.cost < CHEAP_MELEE:
		return "cheap melee"
	return unit.role


static func formation(army: Array, row: String) -> Array:
	# The units of a row from the middle of the field outwards: by band, then in the order
	# they were bought. Attackers hit the front of the formation first.
	var units := row_of(army, row)
	var sorted_units := []
	for b in BANDS[row]:
		sorted_units += units.filter(func(unit): return band(unit) == b)
	return sorted_units


static func has_kondor(army: Array) -> bool:
	return army.any(func(unit): return unit.ability == "support")


# ---------- Fighting ----------
# A fight is a series of group attacks, the sides taking turns: pick one of your troop
# types, then its target, and every ready unit of that type attacks it, one after another.
# Units that weren't needed (the target already fell) stay ready for a later turn. Troop
# types with an area or automatic attack (the wheel, the Kondor, the Harpy) need no
# target. The fight ends when every unit has acted. The AI picks with ai_choice.
# (main.gd plays a group attack unit by unit, like units.py's group_attack.)

const HERO := "hero"  # a target: the enemy hero


static func raise_wall(army: Array, log: Array, whose: String) -> bool:
	# A Protective Wall (Taunt, 20 HP) for the next fight. Returns false if the side already
	# has one (one at a time). whose: "your" or "the Goblin King's", for the log.
	if army.any(func(u): return u.ability == "wall"):
		log.append("There's already a Protective Wall.")
		return false
	army.append(Unit.new(PROTECTIVE_WALL))
	log.append("A Protective Wall rises in front of %s troops!" % whose)
	return true


static func end_of_fight(army: Array, enemy_army: Array, log := []) -> void:
	# After every fight: insults wear off a little, Storm and Jungle Juice wear off, and
	# Protective Walls crumble.
	for units in [army, enemy_army]:
		for unit in units.duplicate():
			unit.weakened = max(0, unit.weakened - 1)
			unit.stunned = false
			unit.berserk = false
			unit.barrier = false
			unit.drinking = false
			if unit.ability == "wall":
				units.erase(unit)
				log.append("The Protective Wall crumbles.")


static func new_poison(you_mushroom := false, enemy_mushroom := false) -> Dictionary:
	# The heroes' state in fights, kept across the fights of a boss: their poison ("you":
	# damage per fight, "enemy": ..., "you_turns": fights left before it wears off,
	# "enemy_turns": ...) and the Magic Mushroom ("you_mushroom", "enemy_mushroom": it blocks
	# the next attack on that hero, once per boss; shop.gd).
	return {"you": 0, "enemy": 0, "you_turns": 0, "enemy_turns": 0,
		"you_mushroom": you_mushroom, "enemy_mushroom": enemy_mushroom}


static func mushroom_blocks(poison: Dictionary, hero_side: String, attacker: String, log: Array) -> bool:
	# The Magic Mushroom: blocks this attack on the hero of hero_side, then it's gone.
	if not poison.get(hero_side + "_mushroom", false):
		return false
	poison[hero_side + "_mushroom"] = false
	log.append("A Magic Mushroom pops up and blocks the %s's attack!" % attacker)
	return true


static func poison_tick(amount: int, turns: int) -> Array:
	# One poison tick: [damage now, poison left, ticks left]. It wears off after its last tick.
	turns -= 1
	return [amount, amount if turns > 0 else 0, max(turns, 0)]


static func begin_fight(army: Array, enemy_army: Array, poison: Dictionary, log: Array) -> void:
	# Start of a fight: nobody has acted yet. Units still charging up (cooldown) just
	# charge: their turn is used up, they can't be picked this fight.
	for pair in [["you", army], ["enemy", enemy_army]]:
		var units: Array = pair[1]
		for unit in units.duplicate():
			unit.acted = unit.ability == "wall" or unit.stunned  # a wall never acts
			if unit.stunned:
				log.append("%s is blown off course by the storm and sits this fight out." % unit.name)
			if not unit.acted and not unit.bite and unit.charge + 1 < attack_cooldown(unit):
				unit_turn(unit, units, [], 0, "", log, poison, pair[0])


static func fights_until_attack(unit: Unit) -> int:
	# Between fights: in how many fights the unit attacks (1 = the next one). Units still
	# charging (cooldown) sit the coming fights out (begin_fight).
	return max(1, attack_cooldown(unit) - unit.charge)


static func attack_cooldown(unit: Unit) -> int:
	# Fights between two attacks: the cooldown, or for a back-row Phoenix its fire breath.
	return FIRE_COOLDOWN if breathes_fire(unit) else unit.cooldown


static func breathes_fire(unit: Unit) -> bool:
	# A Phoenix in the back row breathes fire instead of attacking (part B #6).
	return unit.fire > 0 and unit.row == "back"


static func ready_groups(army: Array) -> Dictionary:
	# The troop types that can still act this fight: {name: [ready units]}, in buy order.
	var groups := {}
	for unit in army:
		if not unit.acted:
			if not groups.has(unit.name):
				groups[unit.name] = []
			groups[unit.name].append(unit)
	return groups


static func needs_target(unit: Unit) -> bool:
	# Area and automatic attacks (wheel, fire, Kondor, Harpy) need no target.
	return not unit.ability in ["wheel", "support", "insult"] and not breathes_fire(unit)


static func taunters(defenders: Array) -> Array:
	# The enemy units with Taunt: while any lives, attacks must go to them.
	return defenders.filter(func(d): return d.taunt)


static func targets(_unit: Unit, defenders: Array) -> Array:
	# Who a unit may attack: any enemy unit in either row, or the enemy hero (HERO).
	# While the enemy has Taunt units (tanks, the Protective Wall), only those.
	var taunting := taunters(defenders)
	if not taunting.is_empty():
		return taunting
	return defenders + [HERO]


static func ai_choice(attackers: Array, defenders: Array) -> Array:
	# The AI's group attack: area attacks first (the wheel), then the support troops,
	# then the hardest-hitting group. Returns [units, target] or [] if nobody can act.
	var groups := ready_groups(attackers)
	if groups.is_empty():
		return []
	var rank := {"wheel": 0, "insult": 1, "support": 2}
	var best = null
	var best_key := 0
	for unit_name in groups:
		var units: Array = groups[unit_name]
		var power := 0
		for u in units:
			power += u.attack
		var area: int = 0 if breathes_fire(units[0]) else 3  # fire, like the wheel, goes first
		var key: int = mini(rank.get(units[0].ability, 3), area) * 100000 - power  # lowest goes first
		if best == null or key < best_key:
			best = unit_name
			best_key = key
	var chosen: Array = groups[best]
	if not needs_target(chosen[0]):
		return [chosen, null]
	return [chosen, ai_target(chosen, attackers, defenders)]


static func ai_target(units: Array, attackers: Array, defenders: Array) -> Variant:
	# Bees: the toughest unpoisoned unit (so the poison has time to work), else the hero.
	# Others: their favourite, else the priciest unit the group can kill, else the enemy
	# hero if it can be reached, else the weakest unit (focus fire).
	var options := targets(units[0], defenders)
	# A barrier (Pietr's passive) blocks everything: leave that troop alone if possible
	var unshielded := options.filter(func(t): return not t is Unit or not t.barrier)
	if not unshielded.is_empty():
		options = unshielded
	var troops := options.filter(func(t): return t is Unit)
	if troops.is_empty():
		return options[0] if not options.is_empty() else null
	if units[0].ability == "poison":
		var fresh := troops.filter(func(t): return t.poison == 0)
		if fresh.is_empty():
			return options[-1]
		var best = fresh[0]
		for t in fresh:
			if t.hp > best.hp:
				best = t
		return best
	for t in troops:
		if t.family == units[0].prefers:
			return t
	var damage := 0
	for u in units:
		damage += u.attack
	var killable := troops.filter(func(t): return t.hp <= damage)
	if not killable.is_empty():
		killable.sort_custom(func(a, b): return a.cost > b.cost)
		return killable[0]
	if HERO in options:
		return HERO
	troops.sort_custom(func(a, b): return a.hp < b.hp)
	return troops[0]





static func poison_heroes(poison: Dictionary, hp: int, boss_hp: int, boss_name: String, log: Array) -> Array:
	# End of a fight: poisoned heroes take their poison. Returns [your hp, boss hp].
	# One tick each.
	var hps := {"you": hp, "enemy": boss_hp}
	for pair in [["you", "you"], ["enemy", boss_name]]:
		var side: String = pair[0]
		if poison[side]:
			var tick := poison_tick(poison[side], poison[side + "_turns"])
			poison[side] = tick[1]
			poison[side + "_turns"] = tick[2]
			hps[side] -= tick[0]
			log.append("Poison burns %s for %d damage!" % [pair[1], tick[0]])
			if not poison[side]:
				log.append("The poison on %s wears off." % pair[1])
	return [hps["you"], hps["enemy"]]


static func other_side(side: String) -> String:
	return "enemy" if side == "you" else "you"





static func unit_turn(unit: Unit, attackers: Array, defenders: Array, hero_hp: int,
		hero_name: String, log: Array, poison := {}, side := "you", target: Variant = null) -> Array:
	# One unit's turn: poison hurts, the Frog may cure, then charge up and attack if
	# charged. hero_hp/hero_name: the enemy hero. poison: the heroes' poison (new_poison);
	# side: whose unit this is ("you" or "enemy"). target: the unit (or HERO) it attacks;
	# null: it picks one itself.
	# Returns [hero hp, loot dropped by defenders that died].
	var loot := 0
	unit.acted = true
	unit.turns += 1
	if unit.poison:
		var tick := poison_tick(unit.poison, unit.poison_turns)
		unit.poison = tick[1]
		unit.poison_turns = tick[2]
		if unit.barrier:  # the barrier blocks the poison too
			tick[0] = 0
		unit.hp -= tick[0]
		log.append("Poison burns %s for %d damage.%s" % [unit.name, tick[0],
				"" if unit.poison else " It wears off."])
		if unit.hp <= 0:
			log.append("%s has fallen!" % unit.name)
			attackers.erase(unit)
			return [hero_hp, 0]
	if unit.ability == "cure" and unit.turns % CURE_EVERY == 0:
		cure(unit, attackers, poison, side, log)
	if unit.bite:
		var bitten := kondor_bite(unit, defenders, hero_hp, hero_name, log, poison, side)
		hero_hp = bitten[0]
		loot = bitten[1]
	unit.charge += 1
	if unit.charge < attack_cooldown(unit):
		return [hero_hp, loot]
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
		var pecked = insult(unit, defenders, log)
		if pecked == null:
			pecked = pick_target(unit, defenders)
		if pecked != null:
			loot += hit(unit, pecked, unit.attack, defenders, log)
	else:
		if target == null:
			var options := targets(unit, defenders)
			target = options[0] if not options.is_empty() else null
		if typeof(target) == TYPE_STRING:  # HERO
			hero_hp = hit_hero(unit, attackers, hero_hp, hero_name, log, poison, side)
		elif target != null:
			loot += hit(unit, target, unit.attack, defenders, log)
	return [hero_hp, loot]


static func pick_target(unit: Unit, defenders: Array):
	# A target picked without being told (the Harpy's peck): a Taunt unit if there is one,
	# else its favourite, else the front of the formation, preferring units that already
	# had their turn this fight (so every unit gets a chance to act).
	var troops := targets(unit, defenders).filter(func(t): return t is Unit)
	var unshielded := troops.filter(func(t): return not t.barrier)  # a barrier blocks it anyway
	if not unshielded.is_empty():
		troops = unshielded
	for t in troops:
		if t.family == unit.prefers:
			return t
	var in_line := (formation(defenders, "front") + formation(defenders, "back")).filter(
			func(d): return d in troops)
	var acted := in_line.filter(func(d): return d.acted)
	if not acted.is_empty():
		return acted[0]
	return in_line[0] if not in_line.is_empty() else null


static func has_goblins(army: Array) -> bool:
	return army.any(func(u): return u.ability == "drunk")


static func drink(army: Array, log: Array, owner: String) -> void:
	# Before a fight: all of this side's Goblins drink (until the fight ends).
	var goblins := army.filter(func(u): return u.ability == "drunk")
	for goblin in goblins:
		goblin.drinking = true
	if not goblins.is_empty():
		log.append("%s pours another round: %d Goblins drink! +%d%% damage, %d%% misses this fight." % [
				owner, goblins.size(), DRINK_BONUS, DRINK_MISS])


static func ai_drinks(own_hp: int, own_max: int, foe_hp: int, foe_max: int) -> bool:
	# The AI's drinking rule: when its HP share is below the other hero's, take the risk.
	return float(own_hp) / own_max < float(foe_hp) / foe_max


static func is_drunk_miss(unit: Unit, log: Array) -> bool:
	if unit.ability != "drunk":
		return false
	var roll := randi_range(1, 100)
	if roll > (DRINK_MISS if unit.drinking else DRUNK_MISS):
		return false
	log.append("%s hiccups and swings at thin air! (rolled %d)" % [unit.name, roll])
	return true


static func cure(frog: Unit, army: Array, poison: Dictionary, side: String, log: Array) -> void:
	# The Frog clears the poison of its whole side, its hero included.
	var poisoned := army.filter(func(u): return u.poison > 0)
	var hero_poisoned: bool = poison.get(side, 0) > 0
	if poisoned.is_empty() and not hero_poisoned:
		return
	for u in poisoned:
		u.poison = 0
		u.poison_turns = 0
	if hero_poisoned:
		poison[side] = 0
		poison[side + "_turns"] = 0
	log.append("%s croaks a healing song: the poison is cured!" % frog.name)


static func hit_hero(unit: Unit, army: Array, hero_hp: int, hero_name: String, log: Array,
		poison := {}, side := "you") -> int:
	# side: whose unit is hitting; the other hero gets poisoned by Bees.
	if is_drunk_miss(unit, log):
		return hero_hp
	if mushroom_blocks(poison, other_side(side), unit.name, log):
		return hero_hp
	var damage := berserk_damage(unit, unit.attack)
	hero_hp -= damage
	log.append("%s hits %s for %d damage!" % [unit.name, hero_name, damage])
	if unit.ability == "poison" and not poison.is_empty():
		var foe := other_side(side)
		poison[foe] += 1
		poison[foe + "_turns"] = POISON_TURNS
		var who := "You are" if hero_name == "you" else "%s is" % title(hero_name)
		log.append("%s poisoned! (%d per fight, for %d fights)" % [who, poison[foe], POISON_TURNS])
	unit.hp -= HERO_RETALIATION
	log.append("%s fights back for %d damage!" % [hero_name, HERO_RETALIATION])
	if unit.hp <= 0:
		log.append("%s has fallen!" % unit.name)
		army.erase(unit)
	return hero_hp


static func kondor_throw(kondor: Unit, army: Array, hero_hp: int, hero_name: String, log: Array,
		poison := {}, side := "enemy") -> int:
	# The Kondor hurls one Goblin over the battle, straight at the hero. Goodbye, Goblin.
	var goblins := army.filter(func(unit): return unit.ability == "drunk")
	if goblins.is_empty():
		return hero_hp
	var goblin: Unit = goblins[0]
	var damage := berserk_damage(goblin, goblin.attack) * THROW_MULTIPLIER  # drinking counts, no miss
	army.erase(goblin)
	if mushroom_blocks(poison, other_side(side), "thrown " + goblin.name, log):
		return hero_hp
	log.append("%s throws an %s at %s for %d damage! The Goblin did not survive."
			% [kondor.name, goblin.name, hero_name, damage])
	return hero_hp - damage


static func kondor_bite(kondor: Unit, defenders: Array, hero_hp: int, hero_name: String,
		log: Array, poison := {}, side := "enemy") -> Array:
	# Every few rounds the Kondor bites your priciest unit (any row), or you if you
	# have no units. Returns [hero hp, loot dropped].
	kondor.bite_charge += 1
	if kondor.bite_charge < kondor.bite_cooldown:
		return [hero_hp, 0]
	kondor.bite_charge = 0
	if defenders.is_empty():
		if mushroom_blocks(poison, other_side(side), kondor.name, log):
			return [hero_hp, 0]
		log.append("%s bites %s for %d damage! Chomp!" % [kondor.name, hero_name, kondor.bite])
		return [hero_hp - kondor.bite, 0]
	var target: Unit = null
	for defender in defenders:  # the priciest, leaving a barrier alone if it can
		if target == null or (target.barrier and not defender.barrier) \
				or (defender.barrier == target.barrier and defender.cost > target.cost):
			target = defender
	log.append("%s lunges across the battlefield, jaws wide open!" % kondor.name)
	return [hero_hp, hit(kondor, target, kondor.bite, defenders, log)]


static func insult(harpy: Unit, defenders: Array, log: Array):
	# The Harpy screeches insults at every Gnome and Archer: weakened, they take double
	# damage for a while. Returns the one it pecks (one of them, or a Taunt unit if the
	# enemy has one), or null.
	var targets := defenders.filter(func(d): return d.family in INSULT_TARGETS)
	if targets.is_empty():
		return null
	for target in targets:
		target.weakened = WEAKENED_FIGHTS + 1  # this fight counts too: wears off at fight ends
	log.append("%s screeches insults at all the Gnomes and Archers! They're weakened: double damage for %d more fights."
			% [harpy.name, WEAKENED_FIGHTS])
	return pick_target(harpy, defenders if not taunters(defenders).is_empty() else targets)


static func breathe_fire(phoenix: Unit, defenders: Array, log: Array) -> int:
	# A back-row Phoenix breathes fire over every enemy troop (Taunt or not).
	if not defenders.is_empty():
		log.append("%s breathes fire over the whole enemy army!" % phoenix.name)
	var loot := 0
	for target in defenders.duplicate():
		if target in defenders:
			loot += hit(phoenix, target, phoenix.fire, defenders, log)
	return loot


static func wheel_attack(skelly: Unit, army: Array, defenders: Array, log: Array) -> int:
	# Hits the front row (at most WHEEL_TARGETS troops, from the middle out). With a Kondor
	# around, the wheel rolls down its back, over the front row and into the back row, harder.
	var damage := skelly.attack
	var row := "front" if not row_of(defenders, "front").is_empty() else "back"
	if has_kondor(army) and not row_of(defenders, "back").is_empty():
		damage = damage * WHEEL_COMBO / 100
		row = "back"
		log.append("%s rolls the wheel down the Kondor's back!" % skelly.name)
	elif not defenders.is_empty():
		log.append("%s launches the wheel!" % skelly.name)
	var targets := formation(defenders, row).slice(0, WHEEL_TARGETS)
	var loot := 0
	for target in targets:
		loot += hit(skelly, target, damage, defenders, log)
	return loot


static func hit(unit: Unit, target: Unit, damage: int, defenders: Array, log: Array) -> int:
	# One unit hits another. Returns the chips the target dropped (if it died), else 0.
	if is_drunk_miss(unit, log):
		return 0
	if target.barrier:
		log.append("%s's barrier blocks the %s's attack!" % [target.name, unit.name])
		return 0
	if unit.ability == "wheel" and target.shell:
		target.shell = false
		log.append("The %s's shell blocks the wheel and cracks!" % target.name)
		return 0
	damage = berserk_damage(unit, damage)
	var effective := " (berserk)" if unit.berserk and unit.role == "melee" else ""
	if target.family == unit.prefers:
		damage *= BONUS_MULTIPLIER
		effective += " Super effective!"
	if target.weakened:
		damage *= WEAKENED_MULTIPLIER
		effective += " (weakened)"
	target.hp -= damage
	log.append("%s hits %s for %d damage.%s" % [unit.name, target.name, damage, effective])
	if target.hp > 0:
		if unit.ability == "poison":
			target.poison += 1
			target.poison_turns = POISON_TURNS
			log.append("%s is poisoned! (%d per turn, for %d turns)" % [target.name, target.poison, POISON_TURNS])
		return 0

	if not fall(target, defenders, log):
		return 0
	return drop_loot(target, log)


static func fall(target: Unit, defenders: Array, log: Array) -> bool:
	# A unit at 0 HP: a Phoenix may rise from the ashes, anything else leaves the field.
	# Returns true if it's gone.
	if target.ability == "rebirth":
		var roll := randi_range(1, 100)
		if roll <= target.rebirth:
			target.hp = target.max_hp / 2
			log.append("%s rises from the ashes with %d hp! (rolled %d, needed %d or less)"
					% [target.name, target.hp, roll, target.rebirth])
			return false
		log.append("%s stays in the ashes. (rolled %d)" % [target.name, roll])
	log.append("%s has fallen!" % target.name)
	defenders.erase(target)
	return true


static func give_barrier(unit: Unit, log: Array, owner: String) -> void:
	# Pietr's passive (Rules.gives_barrier): one troop is shielded from all damage for the
	# next fight. One at a time: no stacking.
	unit.barrier = true
	log.append("%s's Ace! A shimmering barrier shields %s for the next fight." % [owner, unit.name])


static func ai_barrier(army: Array) -> Unit:
	# The AI shields its priciest troop (not the Protective Wall).
	var best: Unit = null
	for u in army:
		if u.ability != "wall" and (best == null or u.cost > best.cost):
			best = u
	return best


static func harm(target: Unit, damage: int, defenders: Array, log: Array, source: String) -> void:
	# Damage from an effect card (no attacker, no loot): `source` names it in the log.
	if target.barrier:
		log.append("%s's barrier blocks the %s!" % [target.name, source])
		return
	target.hp -= damage
	log.append("%s hits %s for %d damage." % [source, target.name, damage])
	if target.hp <= 0:
		fall(target, defenders, log)


static func berserk_damage(unit: Unit, damage: int) -> int:
	# Jungle Juice: a berserk melee troop deals JUICE_BONUS % more; a drinking Goblin
	# DRINK_BONUS % more.
	if unit.berserk and unit.role == "melee":
		damage = damage * (100 + JUICE_BONUS) / 100
	if unit.drinking:  # a Goblin made to drink (part B #7)
		damage = damage * (100 + DRINK_BONUS) / 100
	return damage


static func drop_loot(unit: Unit, log: Array) -> int:
	# Only called when your units kill an enemy, so folds and retaliation never drop any.
	if not unit.loot:
		return 0
	var roll := randi_range(1, 100)
	if roll > unit.loot:
		return 0
	log.append("The %s drops %d chips! (rolled %d, needed %d or less)" % [unit.name, LOOT_CHIPS, roll, unit.loot])
	return LOOT_CHIPS


static func fold_penalty(army: Array, log: Array) -> void:
	for unit in army.duplicate():
		unit.hp -= FOLD_DAMAGE
		log.append("%s suffers %d damage while retreating." % [unit.name, FOLD_DAMAGE])
		if unit.hp <= 0:
			log.append("%s has fallen!" % unit.name)
			army.erase(unit)


# ---------- Heroes ----------

static func title(hero_name: String) -> String:
	# For the start of a sentence: "the Goblin King" -> "The Goblin King".
	return hero_name.left(1).to_upper() + hero_name.substr(1)


static func count_named(army: Array, unit_name: String) -> int:
	# Units of a troop family: "Gnome" counts Gnome Brawlers too
	return army.filter(func(unit): return unit.family == unit_name).size()


static func family(unit) -> String:
	# The troop a unit (or unit type) is a variant of, or its own name: "Gnome" for a Gnome
	# Brawler. Favourite targets, insults and the AI's wishes go by family.
	if unit is Dictionary:
		return unit.get("base", unit["name"])
	return unit.family


static func wish(hero_key: String, army: Array, opponent: Array, boss_level := 1) -> Dictionary:
	# The troop an AI hero wants most.
	if hero_key == "pietr":
		return pietr_wish(army, opponent, boss_level)
	return goblin_wish(army, opponent, boss_level)


static func pietr_wish(army: Array, opponent: Array, boss_level := 1) -> Dictionary:
	# Archers against a Kondor, a Phoenix against Skellies, a Turtle for every 3 other
	# troops (boss 2+), Gnomes otherwise.
	if count_named(opponent, "Bulbous Kondor") > 0 and count_named(army, "Elven Archer") < 2:
		return ARCHER
	if count_named(opponent, "Mr Skelly") >= 2 and count_named(army, "Phoenix") == 0:
		return PHOENIX
	var turtles := count_named(army, "Turtle")
	if boss_level >= 2 and turtles < (army.size() - turtles + 2) / 3:
		return TURTLE
	return GNOME


static func goblin_wish(army: Array, opponent: Array, boss_level := 1) -> Dictionary:
	var insultable := opponent.filter(func(unit): return unit.family in INSULT_TARGETS).size()
	# A Kondor once there's an army for it to help
	if count_named(army, "Bulbous Kondor") == 0 and army.size() >= 3:
		return KONDOR
	# About one Skelly for every 3 of your units
	if count_named(army, "Mr Skelly") < max(1, opponent.size() / 3):
		return SKELLY
	# From boss 2: a Harpy for every 3 Gnomes and Archers you have
	if boss_level >= 2 and count_named(army, "Harpy") < insultable / 3:
		return HARPY
	return GOBLIN


# ---------- AI shopping ----------

static func ai_play(hero_key: String, mana: int, deck: TroopDeck, army: Array, opponent: Array,
		log: Array, boss_level := 1, fortifies := 1, cap := MAX_TROOPS) -> Array:
	# An AI side plays troop cards from its hand (deck.hand; troop_deck.gd) before a fight:
	# the troop it wants most, otherwise the priciest it can afford. It saves up if a wanted
	# troop is in its hand and nearly affordable. With a full field it heals its hurt troops
	# and fortifies at most `fortifies` times (the boss: once per poker game, so it doesn't
	# sink all its mana into one troop). Effect cards: Effects.ai_play_effects, after this.
	# Returns [mana left, the cards it played].
	var owner := title(HEROES[hero_key]["name"])
	var played := []
	var fortified := 0
	while true:
		var troops := deck.hand.filter(func(c): return c.get("kind", "troop") != "effect")
		var card: Dictionary
		if field_full(army, cap):  # the cap: reinforce instead (heal the hurt, fortify once)
			var healing := army.any(func(u): return u.ability != "wall" and u.hp < u.max_hp)
			var result := ai_reinforce(mana, troops, army, log, owner, fortified < fortifies)
			if result[1] == null:
				break
			mana = result[0]
			card = result[1]
			fortified += 0 if healing else 1
		else:
			var wanted_name: String = wish(hero_key, army, opponent, boss_level)["name"]
			var affordable := troops.filter(func(c): return c["cost"] <= mana)
			var wished := troops.filter(func(c): return family(c) == wanted_name)
			var nearly: bool = not wished.is_empty() and mana >= wished[0]["cost"] / 2
			if nearly and not wished.any(func(c): return c in affordable):
				log.append("%s is saving up for a %s..." % [owner, wished[0]["name"]])
				break
			if affordable.is_empty():
				break
			var wanted := affordable.filter(func(c): return family(c) == wanted_name)
			if not wanted.is_empty():
				card = wanted[0]
			else:
				card = affordable[0]
				for other in affordable:
					if other["cost"] > card["cost"]:
						card = other
			mana = buy_unit(card, army, mana, log, owner, "", cap)
			deck.summoned(card, army.back())  # its card goes to the graveyard when it dies
		deck.play(card)
		played.append(card)
	return [mana, played]


# ---------- Battle preview (Godot only: playtest round 2, #4) ----------
# During the buy phase: the next fight played out on copies of both armies, both sides
# picked by ai_choice (as the Auto button would), PREVIEW_TRIES times (drunk misses and
# rebirths are random). It's an estimate: your own picks can change the fight.

const PREVIEW_TRIES := 20


static func preview_fight(army: Array, enemy_army: Array, you_first: bool, poison: Dictionary,
		player_hp: int, enemy_hp: int, boss_name: String) -> Dictionary:
	# Returns {"order": {unit: its group's turn number in the first try (1 = first)},
	# "you": average damage you deal, "enemy": average damage the boss deals}.
	var order := {}
	var dealt := {"you": 0.0, "enemy": 0.0}
	seed(1)  # the same estimate every time you look (randomize() below gives the game its luck back)
	for attempt in PREVIEW_TRIES:
		var originals := {}
		var sides := {"you": [], "enemy": []}
		for side in sides:
			for unit in (army if side == "you" else enemy_army):
				var copy: Unit = unit.clone()
				originals[copy] = unit
				sides[side].append(copy)
		var everyone: Array = sides["you"] + sides["enemy"]
		var hp_before := {}
		for copy in everyone:
			hp_before[copy] = copy.hp
		var hps := {"you": player_hp, "enemy": enemy_hp}
		var heroes_poison := poison.duplicate()
		begin_fight(sides["you"], sides["enemy"], heroes_poison, [])
		var side := "you" if you_first else "enemy"
		var turn := 0
		while hps["you"] > 0 and hps["enemy"] > 0:
			var attackers: Array = sides[side]
			var defenders: Array = sides[other_side(side)]
			if ready_groups(attackers).is_empty():
				if ready_groups(defenders).is_empty():
					break
				side = other_side(side)
				continue
			var choice := ai_choice(attackers, defenders)
			turn += 1
			var target: Variant = choice[1]
			for unit in choice[0]:
				if target is Unit and not target in defenders:
					break  # it has fallen: the others weren't needed
				if not unit in attackers:
					continue  # died on the way (poison)
				if attempt == 0 and not order.has(originals[unit]):
					order[originals[unit]] = turn
				var foe := other_side(side)
				var foe_name := boss_name if foe == "enemy" else "you"
				hps[foe] = unit_turn(unit, attackers, defenders, hps[foe], foe_name, [],
						heroes_poison, side, target)[0]
				if hps[foe] <= 0:
					break
			side = other_side(side)
		for copy in everyone:  # damage taken by each unit (a dead one: what it had left)
			var whose := "enemy" if originals[copy] in army else "you"
			dealt[whose] += max(0, hp_before[copy] - max(copy.hp, 0))
		dealt["you"] += enemy_hp - max(hps["enemy"], 0)
		dealt["enemy"] += player_hp - max(hps["you"], 0)
	randomize()
	return {"order": order, "you": dealt["you"] / PREVIEW_TRIES, "enemy": dealt["enemy"] / PREVIEW_TRIES}
