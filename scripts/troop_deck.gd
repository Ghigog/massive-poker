class_name TroopDeck
extends RefCounted
## Decks of cards (not the poker deck). Port of prototype/deck.py.
##
## Each hero has a collection of 23 unique cards: its 14 troops (7 types + a variant of each,
## units.gd) and the 9 effect cards (effects.gd). At the start of a run each side builds a
## deck of exactly DECK_SIZE cards from its collection: you on the deck screen
## (deck_screen.gd), the AI boss with default_deck. Both decks are used from boss 1 on;
## there are no unlocks for now.
##
## Playing a card: after each poker game you choose up to PICKS different troops from your
## draw pile and buy as many of them as your mana allow; each type you pick uses its card
## (to the discard pile). Effect cards can't be played yet (D5/D6). When the draw pile runs
## out, the discard pile is shuffled back in. Every boss starts with the full deck again.

const DECK_SIZE := 20      # cards in a deck, all different
const PICKS := 3           # troop types (cards) you may pick after every poker game
# The default deck (the boss's, and yours until you change it): everything but these
const DEFAULT_LEFT_OUT := ["Chips to Mana", "Earthquake", "Gale"]

var draw_pile := []
var discard_pile := []


func _init(cards: Array) -> void:
	draw_pile = cards.duplicate()
	draw_pile.shuffle()


func choices() -> Array:
	# The different troops you can pick from the draw pile, cheapest first.
	return unique(draw_pile.filter(func(c): return is_troop(c)))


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
	return unique((draw_pile + discard_pile).filter(func(c): return is_troop(c)))


static func unique(cards: Array) -> Array:
	var found := []
	for card in cards:
		if not card in found:
			found.append(card)
	found.sort_custom(func(a, b): return a["cost"] < b["cost"])
	return found


static func is_troop(card: Dictionary) -> bool:
	# Troop cards summon a unit; the others are effect cards.
	return card.get("kind", "troop") != "effect"


static func unit_type(hero_key: String, unit_name: String) -> Dictionary:
	for t in Units.HEROES[hero_key]["units"]:
		if t["name"] == unit_name:
			return t
	return {}


static func collection(hero_key: String) -> Array:
	# Every card a hero can put in its deck: its 14 troops and the 9 effect cards.
	return Units.HEROES[hero_key]["units"] + Effects.EFFECT_CARDS


static func default_deck(hero_key: String) -> Array:
	# A ready-made deck of DECK_SIZE cards: the whole collection but DEFAULT_LEFT_OUT.
	return collection(hero_key).filter(func(c): return not c["name"] in DEFAULT_LEFT_OUT)


static func valid_deck(cards: Array, hero_key: String) -> bool:
	# Exactly DECK_SIZE different cards, all from the hero's collection.
	var owned: Array = collection(hero_key).map(func(c): return c["name"])
	var names := []
	for c in cards:
		if c["name"] in names or not c["name"] in owned:
			return false
		names.append(c["name"])
	return cards.size() == DECK_SIZE
