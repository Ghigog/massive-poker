class_name TroopDeck
extends RefCounted
## Your personal deck of troop cards (not the poker deck). Port of prototype/deck.py.
##
## Every card is a troop type. After each poker game you choose up to PICKS different units
## from your draw pile and buy as many of them as your points allow. Each type you pick uses
## one card: it goes to the discard pile (the troops stay on the field). So the deck decides
## which troops you can get: once your Phoenix cards are used, no Phoenix until the
## reshuffle. When the draw pile runs out, the discard pile is shuffled back in.
##
## Each boss starts with a fresh deck: your starting cards (Gnomes or Goblins) and the cards
## you unlocked this run. After a boss the unlock shop offers OFFER_SIZE cards (see offer):
## cheap tiers first, pricier tiers after later bosses. Unlocks last one run.
##
## The AI boss doesn't unlock: its deck grows on a schedule. The units that turn up by this
## boss (from_boss: Archers/Skellies at boss 2, Phoenixes/Kondors at 3, Turtles/Harpies at
## 4), plus one of its extras (boss_extras) per level after the first.

const PICKS := 3           # troop types (cards) you may pick after every poker game
const LEVEL_COPIES := 2    # copies of a unit that turns up at a later boss (from_boss)
const UNLOCK_COPIES := 2   # copies added to your deck when you unlock a card
const OFFER_SIZE := 3      # cards the unlock shop shows after a boss

# Starting decks, by unit name: how many copies
const STARTING_DECK := {
	"pietr": {"Gnome": 6},
	"goblin_king": {"Inebriated Goblin": 6},
}

var draw_pile := []
var discard_pile := []


func _init(cards: Array) -> void:
	draw_pile = cards.duplicate()
	draw_pile.shuffle()


func choices() -> Array:
	# The different units you can pick from the draw pile, cheapest first.
	return unique(draw_pile)


func count(card: Dictionary) -> int:
	return draw_pile.count(card)


func take(card: Dictionary, log: Array) -> void:
	# Play a card: it goes from the draw pile to the discard pile. An empty draw pile
	# takes the shuffled discard pile.
	draw_pile.erase(card)
	discard_pile.append(card)
	if draw_pile.is_empty():
		draw_pile = discard_pile
		discard_pile = []
		draw_pile.shuffle()
		log.append("The discard pile is shuffled back into the deck.")


func card_types() -> Array:
	# Every different troop in the whole deck, cheapest first (the deployment shop).
	return unique(draw_pile + discard_pile)


static func unique(cards: Array) -> Array:
	var found := []
	for card in cards:
		if not card in found:
			found.append(card)
	found.sort_custom(func(a, b): return a["cost"] < b["cost"])
	return found


static func unit_type(hero_key: String, unit_name: String) -> Dictionary:
	for t in Units.HEROES[hero_key]["units"]:
		if t["name"] == unit_name:
			return t
	return {}


static func unlockable(hero_key: String) -> Array:
	# The cards a hero can unlock, cheapest first.
	var cards: Array = Units.HEROES[hero_key]["units"].filter(func(t): return t.has("unlock"))
	cards.sort_custom(func(a, b): return a["cost"] < b["cost"])
	return cards


static func deck_cards(hero_key: String, unlocked: Array) -> Array:
	# Your deck at the start of a boss: starting cards + unlocked cards (names).
	var cards := []
	var start: Dictionary = STARTING_DECK[hero_key]
	for unit_name in start:
		for i in start[unit_name]:
			cards.append(unit_type(hero_key, unit_name))
	for t in Units.HEROES[hero_key]["units"]:
		if t["name"] in unlocked:
			for i in UNLOCK_COPIES:
				cards.append(t)
	return cards


static func boss_deck_cards(hero_key: String, boss_level: int) -> Array:
	# The AI boss's deck: starting cards, the units that have turned up by this boss
	# (from_boss) and its free extras (boss_unlocks).
	var cards := deck_cards(hero_key, boss_unlocks(hero_key, boss_level))
	for t in Units.HEROES[hero_key]["units"]:
		if t.get("from_boss", 1) > 1 and Units.available(t, boss_level):
			for i in LEVEL_COPIES:
				cards.append(t)
	return cards


static func boss_extras(hero_key: String) -> Array:
	# The unlockable cards without a from_boss (Frog, Piranha, Bear...), cheapest first.
	return unlockable(hero_key).filter(func(t): return not t.has("from_boss"))


static func boss_unlocks(hero_key: String, boss_level: int) -> Array:
	# The AI boss gets one of its extras per level after the first, cheapest first.
	return boss_extras(hero_key).slice(0, boss_level - 1).map(func(t): return t["name"])


static func max_tier(boss_beaten: int) -> int:
	# The priciest tier the unlock shop offers after this boss: 2 up to boss 2, then 3.
	return 2 if boss_beaten <= 2 else 3


static func offer(hero_key: String, boss_beaten: int, unlocked: Array) -> Array:
	# The cards the unlock shop shows after a boss: up to OFFER_SIZE cards you haven't
	# unlocked, up to max_tier. Tier-1 cards always come first, the rest are random.
	var first := []
	var others := []
	for t in unlockable(hero_key):
		if t["name"] in unlocked or t["tier"] > max_tier(boss_beaten):
			continue
		if t["tier"] == 1:
			first.append(t)
		else:
			others.append(t)
	others.shuffle()
	return (first + others).slice(0, OFFER_SIZE)


static func unlock(card: Dictionary, chips: int, unlocked: Array, log: Array) -> int:
	# Pay chips to add a card to your deck for the rest of the run. Returns chips left.
	if card["name"] in unlocked or chips <= card["unlock"]:
		log.append("Can't unlock that (you need to keep at least 1 chip).")
		return chips
	unlocked.append(card["name"])
	log.append("Unlocked the %s card: %d copies join your deck." % [card["name"], UNLOCK_COPIES])
	return chips - card["unlock"]
