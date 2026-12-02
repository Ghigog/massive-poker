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

# rows: where the unit may stand. The first one is the default.
# key: the name used by shop upgrades (e.g. "archer_attack")
const PLAYER_UNITS := [
	{"name": "Gnome", "key": "gnome", "cost": 30, "attack": 3, "hp": 12, "cooldown": 1,
		"rows": ["front"], "prefers": "Inebriated Goblin"},
	{"name": "Elven Archer", "key": "archer", "cost": 70, "attack": 9, "hp": 12, "cooldown": 2,
		"rows": ["back"], "prefers": "Bulbous Kondor"},
	{"name": "Phoenix", "key": "phoenix", "cost": 140, "attack": 22, "hp": 35, "cooldown": 3,
		"rows": ["front", "back"], "ability": "rebirth", "prefers": "Mr Skelly"},
]

const GOBLIN := {"name": "Inebriated Goblin", "cost": 15, "attack": 3, "hp": 6, "cooldown": 1,
	"rows": ["front"], "ability": "drunk", "essence": 5}
const SKELLY := {"name": "Mr Skelly", "cost": 60, "attack": 3, "hp": 14, "cooldown": 3,
	"rows": ["back"], "ability": "wheel", "essence": 10}
const KONDOR := {"name": "Bulbous Kondor", "cost": 100, "attack": 0, "hp": 50, "cooldown": 2,
	"rows": ["front"], "ability": "support", "bite": 18, "bite_cooldown": 4, "essence": 15}
const ENEMY_UNITS := [GOBLIN, SKELLY, KONDOR]

# One-line descriptions for the buy buttons
const SPECIALS := {
	"Gnome": "front | x2 vs Goblins",
	"Elven Archer": "back | x2 vs Kondor",
	"Phoenix": "front or back | 30% rebirth, x2 vs Skelly",
	"Inebriated Goblin": "front | 10% miss",
	"Mr Skelly": "back | wheel hits your whole front row",
	"Bulbous Kondor": "front | throws Goblins at you, rolls the wheel into your back row, bites 18 every 4 rnd",
}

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


static func row_of(army: Array, row: String) -> Array:
	return army.filter(func(unit): return unit.row == row)


static func has_kondor(army: Array) -> bool:
	return army.any(func(unit): return unit.ability == "support")


# ---------- Fighting ----------

static func turn_order(army: Array, enemy_army: Array, you_first := true) -> Array:
	# Units take turns: your 1st, their 1st, your 2nd... (or theirs first).
	# When one side runs out, the other side's remaining units go one after another.
	var first := army if you_first else enemy_army
	var second := enemy_army if you_first else army
	var order := []
	for i in max(first.size(), second.size()):
		if i < first.size():
			order.append(first[i])
		if i < second.size():
			order.append(second[i])
	return order


static func fight_round(army: Array, enemy_army: Array, hp: int, boss_hp: int, log: Array,
		you_first := true) -> Array:
	# A whole fight at once (for a sim; the game plays the turns one by one).
	# Returns [your hp, boss hp, essence].
	var essence := 0
	for unit in turn_order(army, enemy_army, you_first):
		if hp <= 0 or boss_hp <= 0:
			break
		if unit in army:
			var result := unit_turn(unit, army, enemy_army, boss_hp, "the Goblin King", log)
			boss_hp = result[0]
			essence += result[1]
		elif unit in enemy_army:
			hp = unit_turn(unit, enemy_army, army, hp, "you", log)[0]
		# else: it died (or got thrown) before its turn
	return [hp, boss_hp, essence]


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
	var effective := ""
	if target.name == unit.prefers:
		damage *= BONUS_MULTIPLIER
		effective = " Super effective!"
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


# ---------- Enemy shopping ----------

static func enemy_shopping(points: int, enemy_army: Array, player_army: Array, log: Array) -> int:
	# Buy what the Goblin King wants most. Save up if it's nearly affordable.
	while true:
		var wish := enemy_wish(enemy_army, player_army)
		if points >= wish["cost"]:
			points = buy_unit(wish, enemy_army, points, log, "The Goblin King")
		elif points >= wish["cost"] / 2:
			log.append("The Goblin King is saving up for a %s..." % wish["name"])
			return points
		elif points >= GOBLIN["cost"]:
			points = buy_unit(GOBLIN, enemy_army, points, log, "The Goblin King")
		else:
			return points
	return points


static func enemy_wish(enemy_army: Array, player_army: Array) -> Dictionary:
	var names := enemy_army.map(func(unit): return unit.name)
	# A Kondor once there's an army for it to help
	if not "Bulbous Kondor" in names and enemy_army.size() >= 3:
		return KONDOR
	# About one Skelly for every 3 of your units
	if names.count("Mr Skelly") < max(1, player_army.size() / 3):
		return SKELLY
	return GOBLIN
