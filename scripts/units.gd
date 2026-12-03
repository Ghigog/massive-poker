class_name Units
extends RefCounted
## Unit types and the fight between two armies. Port of prototype/units.py.
##
## Each army has a front row and a back row:
##   - Front-row units hit the enemy front row, then the back row, then the hero.
##   - Back-row units hit the enemy back row first, then the front row, never the hero.
##   - A unit with a favourite target ("prefers") goes for it first, in either row,
##     and deals double damage to it.

# ---------- Settings (placeholder numbers, tune later) ----------

const REBIRTH_CHANCE := 30    # % chance a fallen Phoenix is reborn with half its hp
const BONUS_MULTIPLIER := 2   # damage against the unit you're strong against
const HERO_RETALIATION := 2   # hero fights back so units don't survive indefinitely
const FOLD_DAMAGE := 2        # folding hurts the folder's units a little

const DRUNK_MISS := 10        # % chance an Inebriated Goblin misses
const THROW_MULTIPLIER := 3   # a thrown Goblin hits your hero for 3x its attack (and dies)
const WHEEL_COMBO := 3        # the wheel rolled down a Kondor's back hits 3x harder
const WEAKENED_MULTIPLIER := 2  # an insulted (weakened) unit takes double damage...
const WEAKENED_FIGHTS := 2      # ...for the rest of this fight and the next 2
const INSULT_TARGETS := ["Gnome", "Elven Archer"]  # who the Harpy's insults hurt

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
# from_boss: the first boss where the unit can be bought (default 1)
# essence: % chance to drop 1 essence when killed by the player's units
# unlock: chip cost to unlock the card after a boss (see troop_deck.gd)
# abilities: see units.py ("shell": the first wheel hit does nothing but cracks the shell,
# "insult": weakens a Gnome or Archer and hits it, else hits the nearest troop)
const GNOME := {"name": "Gnome", "key": "gnome", "cost": 25, "attack": 3, "hp": 12, "cooldown": 1,
	"rows": ["front"], "essence": 5}
const ARCHER := {"name": "Elven Archer", "key": "archer", "cost": 70, "attack": 9, "hp": 18, "cooldown": 2,
	"rows": ["back"], "prefers": "Bulbous Kondor", "essence": 10}
const PHOENIX := {"name": "Phoenix", "key": "phoenix", "cost": 100, "attack": 22, "hp": 35, "cooldown": 3,
	"rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly", "essence": 15}
const TURTLE := {"name": "Turtle", "key": "turtle", "cost": 50, "attack": 1, "hp": 45, "cooldown": 1,
	"rows": ["front"], "ability": "shell", "from_boss": 2, "essence": 10}
# Unlockable cards: plain stats for now (tricks later). Tuned with python sim.py cards
const FROG := {"name": "Mini Battle Frog", "key": "frog", "cost": 30, "attack": 4, "hp": 12, "cooldown": 1,
	"rows": ["front"], "unlock": 50, "essence": 5}
const PIRANHA := {"name": "Piranha Plant", "key": "piranha", "cost": 60, "attack": 8, "hp": 30, "cooldown": 2,
	"rows": ["front"], "unlock": 100, "essence": 10}  # in the back row it was too weak (sim)
const BEAR := {"name": "Giant Mechanical Bear", "key": "bear", "cost": 130, "attack": 17, "hp": 70,
	"cooldown": 2, "rows": ["front"], "unlock": 150, "essence": 15}
const PIETR_UNITS := [GNOME, ARCHER, PHOENIX, TURTLE, FROG, PIRANHA, BEAR]

const GOBLIN := {"name": "Inebriated Goblin", "key": "goblin", "cost": 20, "attack": 4, "hp": 8, "cooldown": 1,
	"rows": ["front"], "ability": "drunk", "essence": 5}
const SKELLY := {"name": "Mr Skelly", "key": "skelly", "cost": 60, "attack": 3, "hp": 14, "cooldown": 3,
	"rows": ["back"], "ability": "wheel", "essence": 10}
const KONDOR := {"name": "Bulbous Kondor", "key": "kondor", "cost": 100, "attack": 0, "hp": 50, "cooldown": 2,
	"rows": ["front"], "ability": "support", "bite": 18, "bite_cooldown": 4, "essence": 15}
const HARPY := {"name": "Harpy", "key": "harpy", "cost": 40, "attack": 3, "hp": 10, "cooldown": 2,
	"rows": ["back"], "ability": "insult", "essence": 10, "from_boss": 2}
const BEES := {"name": "Swarm of Bees", "key": "bees", "cost": 25, "attack": 4, "hp": 9, "cooldown": 1,
	"rows": ["front"], "unlock": 50, "essence": 5}
const HELICOPTER := {"name": "Helicopter", "key": "helicopter", "cost": 70, "attack": 10, "hp": 20,
	"cooldown": 2, "rows": ["back"], "unlock": 100, "essence": 10}
const HORSEMAN := {"name": "Headless Horseman", "key": "horseman", "cost": 130, "attack": 18, "hp": 56,
	"cooldown": 2, "rows": ["front"], "unlock": 150, "essence": 15}
const GOBLIN_UNITS := [GOBLIN, SKELLY, KONDOR, HARPY, BEES, HELICOPTER, HORSEMAN]

# Each boss fight opens with the same pool for both sides (Rules.starting_pool).
# An AI hero buys its opening army in this order, as far as the pool goes, and saves the
# rest. You choose. (3 Gnomes, 2 Archers and a Phoenix, or 3 Goblins, 2 Skellies, a Kondor.)
const OPENING_ARMY := [GOBLIN, GOBLIN, GOBLIN, SKELLY, SKELLY, KONDOR]
const PIETR_OPENING := [GNOME, GNOME, GNOME, ARCHER, ARCHER, PHOENIX]

# You pick a hero at the start of a run; the other one is the boss.
# name: how the logs call the hero. The two armies are balanced against each other
# (sim: about the same win rate whichever hero you play). The boss's handicap is
# Rules.BOSS_POINT_RATE.
const HEROES := {
	"pietr": {"name": "Pietr", "units": PIETR_UNITS, "opening": PIETR_OPENING},
	"goblin_king": {"name": "the Goblin King", "units": GOBLIN_UNITS, "opening": OPENING_ARMY},
}
const OTHER_HERO := {"pietr": "goblin_king", "goblin_king": "pietr"}

# What each row means for a unit that can choose (shown in the placement popup)
const ROW_HELP := {
	"front": "Front row: fights in the open and can hit the enemy hero.",
	"back": "Back row: safe until your front row falls, hits the enemy back row first, but never the enemy hero.",
}


static func buy_unit(unit_type: Dictionary, army: Array, points: int, log: Array,
		owner: String, row := "") -> int:
	if points < unit_type["cost"]:
		log.append("Not enough points.")
		return points
	var unit := Unit.new(unit_type, row)
	army.append(unit)
	log.append("%s recruits a %s (%s row)!" % [owner, unit.name, unit.row])
	return points - unit_type["cost"]


static func available(unit_type: Dictionary, boss_level: int) -> bool:
	# Some units only turn up from a later boss on (the Turtle and the Harpy).
	return boss_level >= unit_type.get("from_boss", 1)


static func row_of(army: Array, row: String) -> Array:
	return army.filter(func(unit): return unit.row == row)


static func has_kondor(army: Array) -> bool:
	return army.any(func(unit): return unit.ability == "support")


# ---------- Fighting ----------

static func turn_order(army: Array, enemy_army: Array, you_first := true) -> Array:
	# Units take turns: your 1st, their 1st, your 2nd... (or theirs first).
	# Units placed since the last fight go first on each side.
	# When one side runs out, the other side's remaining units go one after another.
	var mine := fresh_first(army)
	var theirs := fresh_first(enemy_army)
	var first := mine if you_first else theirs
	var second := theirs if you_first else mine
	var order := []
	for i in max(first.size(), second.size()):
		if i < first.size():
			order.append(first[i])
		if i < second.size():
			order.append(second[i])
	return order


static func fresh_first(army: Array) -> Array:
	return army.filter(func(u): return u.fresh) + army.filter(func(u): return not u.fresh)


static func end_of_fight(army: Array, enemy_army: Array) -> void:
	# After every fight: nobody is new any more, and insults wear off a little.
	for unit in army + enemy_army:
		unit.fresh = false
		unit.weakened = max(0, unit.weakened - 1)


static func unit_turn(unit: Unit, attackers: Array, defenders: Array, hero_hp: int,
		hero_name: String, log: Array) -> Array:
	# One unit's turn: charge up, and attack if charged.
	# Returns [hero hp, essence dropped by defenders that died].
	var essence := 0
	if unit.bite:
		var bitten := kondor_bite(unit, defenders, hero_hp, hero_name, log)
		hero_hp = bitten[0]
		essence = bitten[1]
	unit.charge += 1
	if unit.charge < unit.cooldown:
		return [hero_hp, essence]
	unit.charge = 0

	if unit.ability == "support":
		hero_hp = kondor_throw(unit, attackers, hero_hp, hero_name, log)
	elif unit.ability == "wheel":
		essence += wheel_attack(unit, attackers, defenders, log)
	elif unit.ability == "insult":
		# Insults a Gnome or Archer and pecks it (weakened: double damage at once).
		# Nobody to insult: it just pecks the nearest troop.
		var pecked = insult(unit, defenders, log)
		if pecked == null:
			pecked = pick_target(unit, defenders)
		if pecked != null:
			essence += hit(unit, pecked, unit.attack, defenders, log)
	else:
		var target = pick_target(unit, defenders)
		if target != null:
			essence += hit(unit, target, unit.attack, defenders, log)
		elif unit.row == "front":  # back-row units never hit the hero
			hero_hp = hit_hero(unit, attackers, hero_hp, hero_name, log)
	return [hero_hp, essence]


static func pick_target(unit: Unit, defenders: Array):
	# Favourite target first (any row), then the row the unit can reach.
	for defender in defenders:
		if defender.name == unit.prefers:
			return defender
	var first := "back" if unit.row == "back" else "front"
	var second := "front" if unit.row == "back" else "back"
	var reachable := row_of(defenders, first)
	if reachable.is_empty():
		reachable = row_of(defenders, second)
	return reachable[0] if not reachable.is_empty() else null


static func is_drunk_miss(unit: Unit, log: Array) -> bool:
	if unit.ability != "drunk":
		return false
	var roll := randi_range(1, 100)
	if roll > DRUNK_MISS:
		return false
	log.append("%s hiccups and swings at thin air! (rolled %d)" % [unit.name, roll])
	return true


static func hit_hero(unit: Unit, army: Array, hero_hp: int, hero_name: String, log: Array) -> int:
	if is_drunk_miss(unit, log):
		return hero_hp
	hero_hp -= unit.attack
	log.append("%s hits %s for %d damage!" % [unit.name, hero_name, unit.attack])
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
	# have no units. Returns [hero hp, essence dropped].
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
	# The Harpy screeches insults at a Gnome or Archer (one that isn't upset yet, if it
	# can find one). Weakened, it takes double damage for a while. Returns the target or null.
	var targets := defenders.filter(func(d): return d.name in INSULT_TARGETS)
	var calm := targets.filter(func(d): return d.weakened == 0)
	if targets.is_empty():
		return null
	var target: Unit = (calm if not calm.is_empty() else targets).pick_random()
	target.weakened = WEAKENED_FIGHTS + 1  # this fight counts too: it wears off at fight ends
	log.append("%s screeches insults at the %s! It's weakened: double damage for %d more fights."
			% [harpy.name, target.name, WEAKENED_FIGHTS])
	return target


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
	var essence := 0
	for target in targets:
		essence += hit(skelly, target, damage, defenders, log)
	return essence


static func hit(unit: Unit, target: Unit, damage: int, defenders: Array, log: Array) -> int:
	# One unit hits another. Returns 1 if the target died and dropped essence, else 0.
	if is_drunk_miss(unit, log):
		return 0
	if unit.ability == "wheel" and target.shell:
		target.shell = false
		log.append("The %s's shell blocks the wheel and cracks!" % target.name)
		return 0
	var effective := ""
	if target.name == unit.prefers:
		damage *= BONUS_MULTIPLIER
		effective = " Super effective!"
	if target.weakened:
		damage *= WEAKENED_MULTIPLIER
		effective += " (weakened)"
	target.hp -= damage
	log.append("%s hits %s for %d damage.%s" % [unit.name, target.name, damage, effective])
	if target.hp > 0:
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
	return drop_essence(target, log)


static func drop_essence(unit: Unit, log: Array) -> int:
	# Only called when your units kill an enemy, so folds and retaliation never drop any.
	if not unit.essence:
		return 0
	var roll := randi_range(1, 100)
	if roll > unit.essence:
		return 0
	log.append("The %s drops 1 essence! (rolled %d, needed %d or less)" % [unit.name, roll, unit.essence])
	return 1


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
	return army.filter(func(unit): return unit.name == unit_name).size()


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
	var insultable := opponent.filter(func(unit): return unit.name in INSULT_TARGETS).size()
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

static func ai_deploy(hero_key: String, points: int, army: Array, log: Array) -> int:
	# An AI hero's opening army, before any cards are dealt. The rest is saved.
	var hero: Dictionary = HEROES[hero_key]
	for unit_type in hero["opening"]:
		if points >= unit_type["cost"]:
			points = buy_unit(unit_type, army, points, log, title(hero["name"]))
	return points


static func ai_buy(hero_key: String, points: int, choices: Array, army: Array, opponent: Array,
		log: Array, boss_level := 1, picks := 3) -> Array:
	# The AI picks up to `picks` different troops from `choices` (the units left in its
	# deck): the troop it wants most, otherwise the priciest it can afford. It saves up if
	# a wanted troop is nearly affordable. Returns [points left, the cards it bought].
	var owner := title(HEROES[hero_key]["name"])
	choices = choices.duplicate()
	var bought := []
	while not choices.is_empty() and bought.size() < picks:
		var wanted := wish(hero_key, army, opponent, boss_level)
		var affordable := choices.filter(func(card): return card["cost"] <= points)
		if wanted in choices and not wanted in affordable and points >= wanted["cost"] / 2:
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
		points = buy_unit(card, army, points, log, owner)
		choices.erase(card)
		bought.append(card)
	return [points, bought]
