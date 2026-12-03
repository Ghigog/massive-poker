class_name TroopDeck
extends RefCounted
## Your personal deck of troop cards (not the poker deck). Port of prototype/deck.py.
##
## Every card is a troop. After each poker game you draw HAND_SIZE cards and may buy
## each of them once with your points. When the fight starts, all drawn cards (bought or
## not) go to the discard pile. Troops you bought stay on the field.
## When the draw pile runs out, the discard pile is shuffled back in.
##
## Each boss starts with a fresh deck: your starting cards, the cards of units that turn up
## at this boss (Turtle, Harpy: boss 2), and the cards you unlocked with chips after a boss.
## The AI boss gets the unlockable cards on its own as the levels go up, cheapest first.

const HAND_SIZE := 3       # cards drawn after every poker game
const LEVEL_COPIES := 2    # copies of a unit that turns up at a later boss (Turtle, Harpy)
const UNLOCK_COPIES := 2   # copies added to your deck when you unlock a card

# Starting decks, by unit name: how many copies
const STARTING_DECK := {
	"pietr": {"Gnome": 4, "Elven Archer": 2, "Phoenix": 2},
	"goblin_king": {"Inebriated Goblin": 4, "Mr Skelly": 2, "Bulbous Kondor": 2},
}

var draw_pile := []
var discard_pile := []
var hand := []


func _init(cards: Array) -> void:
	draw_pile = cards.duplicate()
	draw_pile.shuffle()


func draw(log: Array, count := HAND_SIZE) -> Array:
	# Draw cards into the hand. An empty draw pile takes the shuffled discard pile.
	for i in count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile
			discard_pile = []
			draw_pile.shuffle()
			log.append("The discard pile is shuffled back into the deck.")
		hand.append(draw_pile.pop_back())
	return hand


func discard_hand() -> void:
	discard_pile += hand
	hand = []


func card_types() -> Array:
	# Every different troop in the deck, cheapest first (the deployment shop).
	var found := []
	for card in draw_pile + discard_pile + hand:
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


static func deck_cards(hero_key: String, boss_level: int, unlocked: Array) -> Array:
	# The cards a deck starts a boss with. unlocked: names of the unlocked cards.
	var cards := []
	var start: Dictionary = STARTING_DECK[hero_key]
	for unit_name in start:
		for i in start[unit_name]:
			cards.append(unit_type(hero_key, unit_name))
	for t in Units.HEROES[hero_key]["units"]:
		if t.get("from_boss", 1) > 1 and Units.available(t, boss_level):
			for i in LEVEL_COPIES:
				cards.append(t)
		if t["name"] in unlocked:
			for i in UNLOCK_COPIES:
				cards.append(t)
	return cards


static func boss_unlocks(hero_key: String, boss_level: int) -> Array:
	# The AI boss gets one unlockable card per level after the first, cheapest first.
	return unlockable(hero_key).slice(0, boss_level - 1).map(func(t): return t["name"])


static func unlock(card: Dictionary, chips: int, unlocked: Array, log: Array) -> int:
	# Pay chips to add a card to your deck for the rest of the run. Returns chips left.
	if card["name"] in unlocked or chips <= card["unlock"]:
		log.append("Can't unlock that (you need to keep at least 1 chip).")
		return chips
	unlocked.append(card["name"])
	log.append("Unlocked the %s card: %d copies join your deck." % [card["name"], UNLOCK_COPIES])
	return chips - card["unlock"]
