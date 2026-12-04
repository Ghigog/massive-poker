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
const FOLD_DAMAGE := 2        # folding hurts the folder's units a little

const DRUNK_MISS := 10        # % chance an Inebriated Goblin misses
const THROW_MULTIPLIER := 3   # a thrown Goblin hits your hero for 3x its attack (and dies)
const WHEEL_COMBO := 2        # the wheel rolled down a Kondor's back hits 2x harder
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
const MAX_TROOPS := 4
const FORTIFY := 25
const POISON_TURNS := 3
const CURE_EVERY := 3

# The Protective Wall (replaces the old Shield wall stance): before a fight you can raise a
# wall for WALL_COST mana. It has Taunt (it must be attacked first), doesn't attack and
# crumbles at the end of the fight. It becomes an effect card later (D6).
const PROTECTIVE_WALL := {"name": "Protective Wall", "role": "tank", "key": "wall", "cost": 40,
	"attack": 0, "hp": 20, "cooldown": 1, "rows": ["front"], "ability": "wall", "taunt": true}
const WALL_COST := 40

# Where units stand in a row, from the middle of the field outwards ("cheap melee": melee
# units costing less than CHEAP_MELEE, the super frontliners). Units nearer the middle
# are also hit first.
const CHEAP_MELEE := 50
const BANDS := {"front": ["cheap melee", "melee", "tank", "support", "ranged"],
	"back": ["ranged", "support", "cheap melee", "melee", "tank"]}

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
# from_boss: the first boss where the unit joins the AI boss's deck (default 1). Boss 1 is
#   Gnomes vs Goblins, then Archers/Skellies, Phoenixes/Kondors, Turtles/Harpies. You
#   unlock every troop except the first one with chips instead (troop_deck.gd).
# role: "support", "melee", "ranged" or "tank": turn order and place in the row (formation)
# loot: % chance to drop LOOT_CHIPS chips when killed by the player's units
# tier: 1-3, by price: which unlock shops can offer the card (TroopDeck.offer)
# unlock: chip cost to unlock the card after a boss, by tier: 150/300/450
# abilities: see units.py ("shell": the first wheel hit does nothing but cracks the shell,
# "insult": weakens every Gnome and Archer, then hits one, else hits the nearest troop,
# "poison": every hit poisons the target, "cure": every CURE_EVERY turns, clears the
# poison of its side and hero)
const GNOME := {"name": "Gnome", "role": "melee", "key": "gnome", "cost": 25, "attack": 18, "hp": 14, "cooldown": 1,
	"rows": ["front"], "loot": 5}
const ARCHER := {"name": "Elven Archer", "role": "ranged", "key": "archer", "cost": 70, "attack": 54, "hp": 18, "cooldown": 2,
	"rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 2}
const PHOENIX := {"name": "Phoenix", "role": "melee", "key": "phoenix", "cost": 100, "attack": 132, "hp": 35, "cooldown": 3,
	"rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15, "tier": 3, "unlock": 450, "from_boss": 3}
const TURTLE := {"name": "Turtle", "role": "tank", "key": "turtle", "cost": 50, "attack": 18, "hp": 40, "cooldown": 1,
	"rows": ["front"], "ability": "shell", "from_boss": 4, "loot": 10, "tier": 2, "unlock": 300, "taunt": true}
# Unlockable cards: plain stats for now (tricks later). Tuned with python sim.py cards
const FROG := {"name": "Mini Battle Frog", "role": "melee", "key": "frog", "cost": 30, "attack": 24, "hp": 12, "cooldown": 1,
	"rows": ["front"], "ability": "cure", "loot": 5, "tier": 1, "unlock": 150}
const PIRANHA := {"name": "Piranha Plant", "role": "melee", "key": "piranha", "cost": 60, "attack": 48, "hp": 30, "cooldown": 2,
	"rows": ["front"], "loot": 10, "tier": 2, "unlock": 300}  # in the back row it was too weak (sim)
const BEAR := {"name": "Giant Mechanical Bear", "role": "tank", "key": "bear", "cost": 130, "attack": 102, "hp": 70,
	"cooldown": 2, "rows": ["front"], "loot": 15, "tier": 3, "unlock": 450, "taunt": true}
# Variants: every troop has a second card, the same troop in another colour with slightly
# different stats (same ability, rows, cooldown, favourite target and price): 7 troops + 7
# variants = 14 troop cards per hero. A variant counts as its base troop wherever a troop is
# named (favourite targets, Harpy insults, the AI's wishes: see `family`) and shares its
# shop upgrades and sounds (base_key). hue: how far its drawing's colours turn round the
# colour wheel (UnitArt). from_boss: the AI boss gets it one boss after the base troop.
# Generated from prototype/units.py (PIETR_VARIANTS, GOBLIN_VARIANTS): keep them the same.
const GNOME_BRAWLER := {"name": "Gnome Brawler", "role": "melee", "key": "gnome_brawler", "cost": 25, "attack": 24, "hp": 11, "cooldown": 1, "rows": ["front"], "loot": 5, "base": "Gnome", "base_key": "gnome", "hue": 0.35, "from_boss": 2, "tier": 1, "unlock": 150}
const LONGBOW := {"name": "Elven Longbow", "role": "ranged", "key": "longbow", "cost": 70, "attack": 66, "hp": 15, "cooldown": 2, "rows": ["back"], "prefers": "Bulbous Kondor", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 3, "base": "Elven Archer", "base_key": "archer", "hue": 0.55}
const FROST_PHOENIX := {"name": "Frost Phoenix", "role": "melee", "key": "frost_phoenix", "cost": 100, "attack": 108, "hp": 42, "cooldown": 3, "rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "loot": 15, "tier": 3, "unlock": 450, "from_boss": 4, "base": "Phoenix", "base_key": "phoenix", "hue": 0.55}
const SNAPPING_TURTLE := {"name": "Snapping Turtle", "role": "tank", "key": "snapping_turtle", "cost": 50, "attack": 30, "hp": 34, "cooldown": 1, "rows": ["front"], "ability": "shell", "from_boss": 5, "loot": 10, "tier": 2, "unlock": 300, "base": "Turtle", "base_key": "turtle", "hue": 0.75, "taunt": true}
const TOAD := {"name": "Mini Battle Toad", "role": "melee", "key": "toad", "cost": 30, "attack": 18, "hp": 15, "cooldown": 1, "rows": ["front"], "ability": "cure", "loot": 5, "tier": 1, "unlock": 150, "base": "Mini Battle Frog", "base_key": "frog", "hue": 0.6, "from_boss": 3}
const FLYTRAP := {"name": "Venus Flytrap", "role": "melee", "key": "flytrap", "cost": 60, "attack": 60, "hp": 25, "cooldown": 2, "rows": ["front"], "loot": 10, "tier": 2, "unlock": 300, "base": "Piranha Plant", "base_key": "piranha", "hue": 0.4, "from_boss": 4}
const PANDA := {"name": "Giant Mechanical Panda", "role": "tank", "key": "panda", "cost": 130, "attack": 84, "hp": 80, "cooldown": 2, "rows": ["front"], "loot": 15, "tier": 3, "unlock": 450, "base": "Giant Mechanical Bear", "base_key": "bear", "hue": 0.5, "from_boss": 5, "taunt": true}
const PIETR_UNITS := [GNOME, ARCHER, PHOENIX, TURTLE, FROG, PIRANHA, BEAR,
	GNOME_BRAWLER, LONGBOW, FROST_PHOENIX, SNAPPING_TURTLE, TOAD, FLYTRAP, PANDA]

const GOBLIN := {"name": "Inebriated Goblin", "role": "melee", "key": "goblin", "cost": 20, "attack": 24, "hp": 8, "cooldown": 1,
	"rows": ["front"], "ability": "drunk", "loot": 5}
const SKELLY := {"name": "Mr Skelly", "role": "ranged", "key": "skelly", "cost": 60, "attack": 18, "hp": 14, "cooldown": 3,
	"rows": ["back"], "ability": "wheel", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 2}
const KONDOR := {"name": "Bulbous Kondor", "role": "tank", "key": "kondor", "cost": 100, "attack": 0, "hp": 50, "cooldown": 2,
	"rows": ["front"], "ability": "support", "bite": 108, "bite_cooldown": 4, "loot": 15, "tier": 3, "unlock": 450, "from_boss": 3, "taunt": true}
const HARPY := {"name": "Harpy", "role": "support", "key": "harpy", "cost": 40, "attack": 18, "hp": 10, "cooldown": 2,
	"rows": ["back"], "ability": "insult", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 4}
const BEES := {"name": "Swarm of Bees", "role": "melee", "key": "bees", "cost": 25, "attack": 24, "hp": 9, "cooldown": 1,
	"rows": ["front"], "ability": "poison", "loot": 5, "tier": 1, "unlock": 150}
const HELICOPTER := {"name": "Helicopter", "role": "ranged", "key": "helicopter", "cost": 70, "attack": 60, "hp": 20,
	"cooldown": 2, "rows": ["back"], "loot": 10, "tier": 2, "unlock": 300}
const HORSEMAN := {"name": "Headless Horseman", "role": "melee", "key": "horseman", "cost": 130, "attack": 108, "hp": 56,
	"cooldown": 2, "rows": ["front"], "loot": 15, "tier": 3, "unlock": 450}
const HUNGOVER_GOBLIN := {"name": "Hungover Goblin", "role": "melee", "key": "hungover_goblin", "cost": 20, "attack": 18, "hp": 10, "cooldown": 1, "rows": ["front"], "ability": "drunk", "loot": 5, "base": "Inebriated Goblin", "base_key": "goblin", "hue": 0.6, "from_boss": 2, "tier": 1, "unlock": 150}
const MRS_SKELLY := {"name": "Mrs Skelly", "role": "ranged", "key": "mrs_skelly", "cost": 60, "attack": 24, "hp": 12, "cooldown": 3, "rows": ["back"], "ability": "wheel", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 3, "base": "Mr Skelly", "base_key": "skelly", "hue": 0.8}
const BALD_KONDOR := {"name": "Bald Kondor", "role": "tank", "key": "bald_kondor", "cost": 100, "attack": 0, "hp": 42, "cooldown": 2, "rows": ["front"], "ability": "support", "bite": 132, "bite_cooldown": 4, "loot": 15, "tier": 3, "unlock": 450, "from_boss": 4, "base": "Bulbous Kondor", "base_key": "kondor", "hue": 0.5, "taunt": true}
const SHRIEKING_HARPY := {"name": "Shrieking Harpy", "role": "support", "key": "shrieking_harpy", "cost": 40, "attack": 12, "hp": 13, "cooldown": 2, "rows": ["back"], "ability": "insult", "loot": 10, "tier": 2, "unlock": 300, "from_boss": 5, "base": "Harpy", "base_key": "harpy", "hue": 0.4}
const WASPS := {"name": "Swarm of Wasps", "role": "melee", "key": "wasps", "cost": 25, "attack": 30, "hp": 7, "cooldown": 1, "rows": ["front"], "ability": "poison", "loot": 5, "tier": 1, "unlock": 150, "base": "Swarm of Bees", "base_key": "bees", "hue": 0.9, "from_boss": 3}
const GYROCOPTER := {"name": "Gyrocopter", "role": "ranged", "key": "gyrocopter", "cost": 70, "attack": 48, "hp": 25, "cooldown": 2, "rows": ["back"], "loot": 10, "tier": 2, "unlock": 300, "base": "Helicopter", "base_key": "helicopter", "hue": 0.5, "from_boss": 4}
const HORSEWOMAN := {"name": "Headless Horsewoman", "role": "melee", "key": "horsewoman", "cost": 130, "attack": 126, "hp": 48, "cooldown": 2, "rows": ["front"], "loot": 15, "tier": 3, "unlock": 450, "base": "Headless Horseman", "base_key": "horseman", "hue": 0.75, "from_boss": 5}
const GOBLIN_UNITS := [GOBLIN, SKELLY, KONDOR, HARPY, BEES, HELICOPTER, HORSEMAN,
	HUNGOVER_GOBLIN, MRS_SKELLY, BALD_KONDOR, SHRIEKING_HARPY, WASPS, GYROCOPTER, HORSEWOMAN]

# Each boss fight opens with a pool of mana (Rules.starting_pool). An AI hero buys its
# opening army in this order (the units it has at this boss), then fills up from its deck.
# You choose. (3 Gnomes, 2 Archers and a Phoenix, or 3 Goblins, 2 Skellies, a Kondor.)
const OPENING_ARMY := [GOBLIN, GOBLIN, GOBLIN, SKELLY, SKELLY, KONDOR]
const PIETR_OPENING := [GNOME, GNOME, GNOME, ARCHER, ARCHER, PHOENIX]

# You pick a hero at the start of a run; the other one is the boss.
# name: how the logs call the hero. The two armies are balanced against each other
# (sim: about the same win rate whichever hero you play). The boss's handicap is
# Rules.BOSS_MANA_RATE.
const HEROES := {
	"pietr": {"name": "Pietr", "units": PIETR_UNITS, "opening": PIETR_OPENING},
	"goblin_king": {"name": "the Goblin King", "units": GOBLIN_UNITS, "opening": OPENING_ARMY},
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


static func field_full(army: Array) -> bool:
	return troop_count(army) >= MAX_TROOPS


static func buy_unit(unit_type: Dictionary, army: Array, mana: int, log: Array,
		owner: String, row := "") -> int:
	if mana < unit_type["cost"]:
		log.append("Not enough mana.")
		return mana
	if field_full(army):
		log.append("The field is full (%d troops): reinforce a troop instead." % MAX_TROOPS)
		return mana
	var unit := Unit.new(unit_type, row)
	army.append(unit)
	log.append("%s recruits a %s (%s row)!" % [owner, unit.name, unit.row])
	return mana - unit_type["cost"]


static func available(unit_type: Dictionary, boss_level: int) -> bool:
	# Some units only turn up from a later boss on (the Turtle and the Harpy).
	return boss_level >= unit_type.get("from_boss", 1)


static func reinforce(unit: Unit, card: Dictionary, mana: int, log: Array, owner: String) -> int:
	# Play a troop card on one of your troops (the field is full): it heals to full, or if
	# it's unhurt it gains FORTIFY % max HP. Costs the card's price. Returns mana left.
	if mana < card["cost"]:
		log.append("Not enough mana.")
		return mana
	if unit.hp < unit.max_hp:
		log.append("%s heals %s to full HP (%d)." % [owner, unit.name, unit.max_hp])
		unit.hp = unit.max_hp
	else:
		var gain: int = max(1, unit.max_hp * FORTIFY / 100)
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


static func raise_wall(army: Array, mana: int, log: Array) -> int:
	# Pay WALL_COST mana for a Protective Wall (Taunt, 20 HP) for the next fight.
	if mana < WALL_COST or army.any(func(u): return u.ability == "wall"):
		log.append("No Protective Wall: one at a time, for %d mana." % WALL_COST)
		return mana
	army.append(Unit.new(PROTECTIVE_WALL))
	log.append("A Protective Wall rises in front of your troops!")
	return mana - WALL_COST


static func end_of_fight(army: Array, enemy_army: Array, log := []) -> void:
	# After every fight: insults wear off a little, and Protective Walls crumble.
	for units in [army, enemy_army]:
		for unit in units.duplicate():
			unit.weakened = max(0, unit.weakened - 1)
			if unit.ability == "wall":
				units.erase(unit)
				log.append("The Protective Wall crumbles.")


static func new_poison() -> Dictionary:
	# The heroes' poison: {"you": damage per fight, "enemy": ..., "you_turns": fights left
	# before it wears off, "enemy_turns": ...}. Kept across fights.
	return {"you": 0, "enemy": 0, "you_turns": 0, "enemy_turns": 0}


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
			unit.acted = unit.ability == "wall"  # a wall never acts
			if not unit.acted and not unit.bite and unit.charge + 1 < unit.cooldown:
				unit_turn(unit, units, [], 0, "", log, poison, pair[0])


static func fights_until_attack(unit: Unit) -> int:
	# Between fights: in how many fights the unit attacks (1 = the next one). Units still
	# charging (cooldown) sit the coming fights out (begin_fight).
	return max(1, unit.cooldown - unit.charge)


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
	# Area and automatic attacks (wheel, Kondor, Harpy) need no target.
	return not unit.ability in ["wheel", "support", "insult"]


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
		var key: int = rank.get(units[0].ability, 3) * 100000 - power  # lowest goes first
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
		var bitten := kondor_bite(unit, defenders, hero_hp, hero_name, log)
		hero_hp = bitten[0]
		loot = bitten[1]
	unit.charge += 1
	if unit.charge < unit.cooldown:
		return [hero_hp, loot]
	unit.charge = 0

	if unit.ability == "support":
		hero_hp = kondor_throw(unit, attackers, hero_hp, hero_name, log)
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
	for t in troops:
		if t.family == unit.prefers:
			return t
	var in_line := (formation(defenders, "front") + formation(defenders, "back")).filter(
			func(d): return d in troops)
	var acted := in_line.filter(func(d): return d.acted)
	if not acted.is_empty():
		return acted[0]
	return in_line[0] if not in_line.is_empty() else null


static func is_drunk_miss(unit: Unit, log: Array) -> bool:
	if unit.ability != "drunk":
		return false
	var roll := randi_range(1, 100)
	if roll > DRUNK_MISS:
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
	var damage := unit.attack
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


static func kondor_throw(kondor: Unit, army: Array, hero_hp: int, hero_name: String, log: Array) -> int:
	# The Kondor hurls one Goblin over the battle, straight at the hero. Goodbye, Goblin.
	var goblins := army.filter(func(unit): return unit.ability == "drunk")
	if goblins.is_empty():
		return hero_hp
	var goblin: Unit = goblins[0]
	var damage := goblin.attack * THROW_MULTIPLIER
	army.erase(goblin)
	log.append("%s throws an %s at %s for %d damage! The Goblin did not survive."
			% [kondor.name, goblin.name, hero_name, damage])
	return hero_hp - damage


static func kondor_bite(kondor: Unit, defenders: Array, hero_hp: int, hero_name: String,
		log: Array) -> Array:
	# Every few rounds the Kondor bites your priciest unit (any row), or you if you
	# have no units. Returns [hero hp, loot dropped].
	kondor.bite_charge += 1
	if kondor.bite_charge < kondor.bite_cooldown:
		return [hero_hp, 0]
	kondor.bite_charge = 0
	if defenders.is_empty():
		log.append("%s bites %s for %d damage! Chomp!" % [kondor.name, hero_name, kondor.bite])
		return [hero_hp - kondor.bite, 0]
	var target: Unit = defenders[0]
	for defender in defenders:
		if defender.cost > target.cost:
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


static func wheel_attack(skelly: Unit, army: Array, defenders: Array, log: Array) -> int:
	# Hits every unit in the front row. With a Kondor around, the wheel rolls down its
	# back, over the front row and into the back row, much harder.
	var damage := skelly.attack
	var targets := row_of(defenders, "front")
	if targets.is_empty():
		targets = row_of(defenders, "back")
	if has_kondor(army) and not row_of(defenders, "back").is_empty():
		damage *= WHEEL_COMBO
		targets = row_of(defenders, "back")
		log.append("%s rolls the wheel down the Kondor's back!" % skelly.name)
	elif not targets.is_empty():
		log.append("%s launches the wheel!" % skelly.name)
	var loot := 0
	for target in targets:
		loot += hit(skelly, target, damage, defenders, log)
	return loot


static func hit(unit: Unit, target: Unit, damage: int, defenders: Array, log: Array) -> int:
	# One unit hits another. Returns the chips the target dropped (if it died), else 0.
	if is_drunk_miss(unit, log):
		return 0
	if unit.ability == "wheel" and target.shell:
		target.shell = false
		log.append("The %s's shell blocks the wheel and cracks!" % target.name)
		return 0
	var effective := ""
	if target.family == unit.prefers:
		damage *= BONUS_MULTIPLIER
		effective = " Super effective!"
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

	if target.ability == "rebirth":
		var roll := randi_range(1, 100)
		if roll <= target.rebirth:
			target.hp = target.max_hp / 2
			log.append("%s rises from the ashes with %d hp! (rolled %d, needed %d or less)"
					% [target.name, target.hp, roll, target.rebirth])
			return 0
		log.append("%s stays in the ashes. (rolled %d)" % [target.name, roll])
	log.append("%s has fallen!" % target.name)
	defenders.erase(target)
	return drop_loot(target, log)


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
	if available(TURTLE, boss_level) and turtles < (army.size() - turtles + 2) / 3:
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
	if available(HARPY, boss_level) and count_named(army, "Harpy") < insultable / 3:
		return HARPY
	return GOBLIN


# ---------- AI shopping ----------

static func ai_deploy(hero_key: String, mana: int, army: Array, opponent: Array,
		card_types: Array, log: Array, boss_level := 1) -> int:
	# An AI hero's deployment, before any cards are dealt: its opening army (the units it
	# has at this boss), then what it wants most from its deck until the mana run out.
	# card_types: the different units in its deck.
	var hero: Dictionary = HEROES[hero_key]
	var owner := title(hero["name"])
	for unit_type in hero["opening"]:
		if unit_type in card_types and mana >= unit_type["cost"] and not field_full(army):
			mana = buy_unit(unit_type, army, mana, log, owner)
	while not field_full(army):
		var affordable := card_types.filter(func(t): return t["cost"] <= mana)
		if affordable.is_empty():
			return mana
		var wanted := wish(hero_key, army, opponent, boss_level)
		var card: Dictionary = affordable[0]
		for other in affordable:
			if other["cost"] > card["cost"]:
				card = other
		if wanted in affordable:
			card = wanted
		mana = buy_unit(card, army, mana, log, owner)
	return mana


static func ai_buy(hero_key: String, mana: int, choices: Array, army: Array, opponent: Array,
		log: Array, boss_level := 1, picks := 3, fortifies := 1) -> Array:
	# The AI picks up to `picks` troop types from `choices` (the different units left in its
	# deck) and buys as many of them as it likes: the troop it wants most, otherwise the
	# priciest it can afford. It saves up if a wanted troop is nearly affordable.
	# When the field is full it heals its hurt troops and fortifies at most `fortifies`
	# times (the boss: once per poker game, so it doesn't sink all its mana into one troop).
	# Returns [mana left, the types it picked: each uses one card].
	var owner := title(HEROES[hero_key]["name"])
	var picked := []
	var fortified := 0
	while true:
		var allowed := picked.duplicate()
		if picked.size() < picks:
			allowed += choices.filter(func(c): return not c in picked)
		if field_full(army):  # the cap: reinforce instead (heal the hurt, fortify once)
			var healing := army.any(func(u): return u.ability != "wall" and u.hp < u.max_hp)
			var result := ai_reinforce(mana, allowed, army, log, owner, fortified < fortifies)
			if result[1] == null:
				break
			mana = result[0]
			fortified += 0 if healing else 1
			if not result[1] in picked:
				picked.append(result[1])
			continue
		var wanted := wish(hero_key, army, opponent, boss_level)
		var affordable := allowed.filter(func(card): return card["cost"] <= mana)
		if wanted in allowed and not wanted in affordable and mana >= wanted["cost"] / 2:
			log.append("%s is saving up for a %s..." % [owner, wanted["name"]])
			break
		if affordable.is_empty():
			break
		var card: Dictionary = affordable[0]
		for other in affordable:
			if other["cost"] > card["cost"]:
				card = other
		if wanted in affordable:
			card = wanted
		mana = buy_unit(card, army, mana, log, owner)
		if not card in picked:
			picked.append(card)
	return [mana, picked]
