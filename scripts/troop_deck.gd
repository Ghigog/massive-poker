class_name TroopDeck
extends RefCounted
## Decks of cards (not the poker deck). Port of prototype/deck.py.
##
## Each hero has a collection of 30 unique cards: its 21 troops (7 types + 2 variants of each,
## units.gd) and the 9 effect cards (effects.gd). At the start of a run each side builds a
## deck of at least DECK_MIN different cards from its collection (no maximum): you on the deck screen
## (deck_screen.gd), the AI boss with default_deck. Both decks are used from boss 1 on;
## there are no unlocks for now.
##
## Playing cards (D2): you hold a hand of up to HAND_SIZE cards. At each new boss the deck
## is shuffled and you draw a hand (for deployment); at the start of every poker game the
## hand is refilled to HAND_SIZE. Before a fight you play cards from your hand with mana: a
## troop card summons one troop (or, with a full field, heals or fortifies one:
## Units.reinforce), an effect card does its trick (D5/D6). A played card is gone for the
## rest of that boss fight; unplayed cards stay in your hand. The next boss starts with the
## full deck again.

const DECK_MIN := 20       # the fewest cards a deck may have (all different, no maximum)
const HAND_SIZE := 6       # cards in your hand: refilled at the start of every poker game
# The default deck (the boss's, and yours until you change it): everything but these
# three effect cards and the third variants (Units.*_VARIANTS_3): 20 cards
const DEFAULT_LEFT_OUT := ["Chips to Mana", "Earthquake", "Gale"]

var cards := []         # all the deck's cards
var draw_pile := []
var hand := []
var played := []        # gone for the rest of this boss fight


func _init(deck_cards: Array) -> void:
	cards = deck_cards.duplicate()
	reset()


func reset() -> void:
	# A new boss: every card back, shuffled, nothing in hand.
	draw_pile = cards.duplicate()
	draw_pile.shuffle()
	hand = []
	played = []


func refill() -> void:
	# Draw until the hand holds HAND_SIZE cards (or the draw pile is empty).
	while hand.size() < HAND_SIZE and not draw_pile.is_empty():
		hand.append(draw_pile.pop_back())


func play(card: Dictionary) -> void:
	# A card from the hand is played: gone for the rest of this boss fight.
	hand.erase(card)
	played.append(card)


func take_back(card: Dictionary) -> void:
	# A troop taken back before the fight (Units.take_back): its card returns to the hand.
	played.erase(card)
	hand.append(card)


func troops_in_hand() -> Array:
	return hand.filter(func(c): return is_troop(c))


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
	# Every card a hero can put in its deck: its 21 troops and the 9 effect cards.
	return Units.HEROES[hero_key]["units"] + Effects.EFFECT_CARDS


static func default_deck(hero_key: String) -> Array:
	# A ready-made deck of DECK_MIN cards: the whole collection but DEFAULT_LEFT_OUT and the
	# third variants.
	var third: Array = (Units.PIETR_VARIANTS_3 + Units.GOBLIN_VARIANTS_3).map(func(c): return c["name"])
	return collection(hero_key).filter(func(c): return not c["name"] in DEFAULT_LEFT_OUT and not c["name"] in third)


static func valid_deck(cards: Array, hero_key: String) -> bool:
	# At least DECK_MIN different cards, all from the hero's collection.
	var owned: Array = collection(hero_key).map(func(c): return c["name"])
	var names := []
	for c in cards:
		if c["name"] in names or not c["name"] in owned:
			return false
		names.append(c["name"])
	return cards.size() >= DECK_MIN


# ---------- Display order (Godot only: the deck screen, your hand, the compendium) ----------

const SECTIONS := ["melee", "ranged", "tank", "support", "effect"]  # in this order
const SECTION_TITLES := {"melee": "Melee", "ranged": "Ranged", "tank": "Tanks", "support": "Support",
	"effect": "Effect cards"}
# Each section's card border colour (deck screen, hand, compendium frames)
const SECTION_COLOURS := {"melee": Color("#e53935"), "ranged": Color("#43a047"), "tank": Color("#1e88e5"),
	"support": Color("#ab47bc"), "effect": Color("#fdd835")}


static func section(card: Dictionary) -> String:
	# Which group a card is shown in: its troop role, or "effect"
	return card.get("role", "melee") if is_troop(card) else "effect"


static func variant_rank(card: Dictionary) -> int:
	# 0: a base troop (or an effect card), 1: its first variant, 2: its third card
	if not card.has("base"):
		return 0
	return 2 if card in Units.PIETR_VARIANTS_3 + Units.GOBLIN_VARIANTS_3 else 1


static func family_name(card: Dictionary) -> String:
	return card.get("base", card["name"])


static func display_order(cards: Array) -> Array:
	# Grouped by section, then by troop (cheapest first) with its variants right after it:
	# Gnome, Gnome Brawler, Gnome Shieldbearer, Elven Archer...
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a, b):
		var ka := [SECTIONS.find(section(a)), a["cost"], family_name(a), variant_rank(a)]
		var kb := [SECTIONS.find(section(b)), b["cost"], family_name(b), variant_rank(b)]
		for i in ka.size():
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)
	return sorted


static func families(cards: Array) -> Array:
	# The cards (in display order) split by troop: [[Gnome, Gnome Brawler, ...], [...]]
	var groups := []
	for card in display_order(cards):
		if groups.is_empty() or family_name(groups[-1][0]) != family_name(card):
			groups.append([])
		groups[-1].append(card)
	return groups
