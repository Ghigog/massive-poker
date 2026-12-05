class_name Effects
extends RefCounted
## Effect cards: the non-troop cards in a hero's collection (troop_deck.gd). Port of
## prototype/effects.py.
##
## Each hero's collection is its 21 troops plus these 9 effect cards; both sides build a
## deck of 20 or more from it. An effect card costs mana like a troop and is gone once played (for
## that boss fight). They are played before a fight (play_effect); the AI uses ai_effect.
##   target: what you click after the card (null: it works at once)

const HAIL := {"name": "Hail", "key": "hail", "kind": "effect", "cost": 30, "target": null,
	"description": "8 damage to every enemy troop."}
const STORM := {"name": "Storm", "key": "storm", "kind": "effect", "cost": 40, "target": null,
	"description": "Enemy ranged troops skip the next fight."}
const GALE := {"name": "Gale", "key": "gale", "kind": "effect", "cost": 35, "target": null,
	"description": "Every enemy troop loses 1 charge: it attacks a fight later."}
const EARTHQUAKE := {"name": "Earthquake", "key": "earthquake", "kind": "effect", "cost": 30, "target": null,
	"description": "4 damage to every troop, on both sides."}
const FIRESTORM := {"name": "Firestorm", "key": "firestorm", "kind": "effect", "cost": 20, "target": null,
	"description": "6 damage to the enemy hero."}
const POTION := {"name": "Health Potion", "key": "potion", "kind": "effect", "cost": 25, "target": "your troop",
	"description": "Heal one of your troops to full HP."}
const JUICE := {"name": "Jungle Juice", "key": "juice", "kind": "effect", "cost": 40, "target": null,
	"description": "Your melee troops deal +50% damage in the next fight (berserk)."}
const WALL := {"name": "Protective Wall", "key": "wall", "kind": "effect", "cost": 40, "target": null,
	"description": "A 20 HP wall with Taunt for the next fight. Doesn't attack, doesn't count toward your 6 troops."}
const CHIPS_TO_MANA := {"name": "Chips to Mana", "key": "chips_to_mana", "kind": "effect", "cost": 0, "target": null,
	"description": "Trade 10 chips for 5 mana."}
const EFFECT_CARDS := [HAIL, STORM, GALE, EARTHQUAKE, FIRESTORM, POTION, JUICE, WALL, CHIPS_TO_MANA]

const HAIL_DAMAGE := 8   # was 3: too little once troops had 12-90 HP
const EARTHQUAKE_DAMAGE := 4
const FIRESTORM_DAMAGE := 6
const CHIPS_PAID := 10   # Chips to Mana: 10 chips...
const MANA_GOT := 5      # ...become 5 mana


static func other(side: String) -> String:
	return "enemy" if side == "you" else "you"


static func can_play(card: Dictionary, mana: int, side: String, armies: Dictionary, chips: Dictionary,
		target: Variant = null) -> bool:
	# Whether `side` ("you" or "enemy") may play the effect card now. armies: {"you": army,
	# "enemy": army}; chips: {"you": n, "enemy": n}; target: the troop it's played on
	# (Health Potion).
	if mana < card["cost"]:
		return false
	match card["key"]:
		"chips_to_mana":
			return chips[side] > CHIPS_PAID  # keep at least 1 chip
		"wall":
			return not armies[side].any(func(u): return u.ability == "wall")
		"potion":
			return target != null and target in armies[side] and target.ability != "wall"
	return true


static func play_effect(card: Dictionary, mana: int, side: String, armies: Dictionary,
		chips: Dictionary, hps: Dictionary, log: Array, owner: String, target: Variant = null) -> int:
	# `side` plays an effect card (check can_play first). hps: {"you": hero hp, "enemy":
	# hero hp}, changed in place (Firestorm). owner: who plays it, for the log. The card
	# costs card["cost"] mana. Returns the mana left.
	var mine: Array = armies[side]
	var theirs: Array = armies[other(side)]
	log.append("%s play%s %s!" % [owner, "" if owner == "You" else "s", card["name"]])
	match card["key"]:
		"hail":
			for unit in theirs.duplicate():
				Units.harm(unit, HAIL_DAMAGE, theirs, log, "Hail")
		"storm":
			for unit in theirs:
				if unit.role == "ranged":
					unit.stunned = true
					log.append("%s will be grounded by the storm next fight." % unit.name)
		"gale":
			for unit in theirs:
				unit.charge = max(0, unit.charge - 1)
			log.append("A gale blows: every enemy troop loses 1 charge.")
		"earthquake":
			for army in [mine, theirs]:
				for unit in army.duplicate():
					Units.harm(unit, EARTHQUAKE_DAMAGE, army, log, "The earthquake")
		"firestorm":
			hps[other(side)] -= FIRESTORM_DAMAGE
			log.append("Firestorm burns the enemy hero for %d damage!" % FIRESTORM_DAMAGE)
		"potion":
			target.hp = target.max_hp
			log.append("%s drinks the potion: back to full HP (%d)." % [target.name, target.max_hp])
		"juice":
			var juiced := mine.filter(func(u): return u.role == "melee")
			for unit in juiced:
				unit.berserk = true
			log.append("%d melee troops go berserk on Jungle Juice: +%d%% damage next fight!"
					% [juiced.size(), Units.JUICE_BONUS])
		"wall":
			Units.raise_wall(mine, log, "your" if owner == "You" else "%s's" % owner)
		"chips_to_mana":
			chips[side] -= CHIPS_PAID
			mana += MANA_GOT
			log.append("%d chips become %d mana." % [CHIPS_PAID, MANA_GOT])
	return mana - card["cost"]


static func ai_effect(card: Dictionary, mana: int, side: String, armies: Dictionary, chips: Dictionary) -> Array:
	# Whether the AI wants to play this effect card now, and on what: [play?, target].
	# Simple rules: area damage when the enemy has several troops, Storm against ranged
	# troops, the Potion on a badly hurt troop, Jungle Juice with 2+ melee troops, a Wall
	# when the enemy has an army, Firestorm always, Chips to Mana when it's rich.
	var mine: Array = armies[side]
	var theirs: Array = armies[other(side)]
	var key: String = card["key"]
	if key == "potion":
		var hurt := mine.filter(func(u): return u.ability != "wall" and u.hp * 2 <= u.max_hp)
		if hurt.is_empty():
			return [false, null]
		hurt.sort_custom(func(a, b): return a.cost > b.cost)
		return [can_play(card, mana, side, armies, chips, hurt[0]), hurt[0]]
	if not can_play(card, mana, side, armies, chips):
		return [false, null]
	var wants := {
		"hail": theirs.size() >= 2,
		"storm": theirs.any(func(u): return u.role == "ranged"),
		"gale": theirs.size() >= 3,
		"earthquake": theirs.size() - mine.size() >= 2,
		"firestorm": true,
		"juice": mine.filter(func(u): return u.role == "melee").size() >= 2,
		"wall": theirs.size() >= 2,
		"chips_to_mana": chips[side] > 400,
	}
	return [wants.get(key, false), null]


static func ai_play_effects(deck: TroopDeck, mana: int, side: String, armies: Dictionary,
		chips: Dictionary, hps: Dictionary, log: Array, owner: String) -> int:
	# An AI side plays the effect cards in its hand it wants (ai_effect), after its troops
	# (Units.ai_play). Returns the mana left.
	for card in deck.hand.filter(func(c): return c.get("kind", "troop") == "effect"):
		var choice := ai_effect(card, mana, side, armies, chips)
		if choice[0]:
			mana = play_effect(card, mana, side, armies, chips, hps, log, owner, choice[1])
			deck.play(card)
	return mana
